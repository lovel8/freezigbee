#include "task_event.h"
#include "SmNetFun.h"

#include <arpa/inet.h>
#include <netinet/in.h>
#include <sys/socket.h>
#include <net/if.h>
#include <errno.h>
#include <ifaddrs.h>
#include <sys/select.h>
#include <sys/time.h>

#define MDNS_GROUP "224.0.0.251"
#define MDNS_PORT         5353
#define BUFFER_SIZE       1024
#define TTL               120                 
#define DEFAULT_IFACE_NAMES "eth0.1,eth0.2,eth0,br-lan,wlan0" 
#define SERVICE_TYPE        "_http._tcp.local" 
#define SERVICE_NAME        "My Web Server"    

#define SERVICE_INSTANCE "zbeconGw01._http._tcp.local" 
#define SERVICE_HOST     "zbeconGw01.local" 
#define SERVICE_PORT     8080     
#define TXT_RECORD      "path=/"   


typedef struct {
    unsigned short id;
    unsigned short flags;
    unsigned short qdcount;
    unsigned short ancount;
    unsigned short nscount;
    unsigned short arcount;
} dns_header;

typedef struct {
    unsigned short priority;
    unsigned short weight;
    unsigned short port;
} srv_record;


struct osal_ep mdns_ep;

char *mdns_ip_addr = NULL;

static void list_available_interfaces(void) 
{
    struct ifaddrs *ifap, *ifa;
    struct sockaddr_in *sa;
    char ip_str[INET_ADDRSTRLEN];

    if (getifaddrs(&ifap) == -1) {
        perror("getifaddrs failed");
        return;
    }

    for (ifa = ifap; ifa; ifa = ifa->ifa_next) {
        if (!ifa->ifa_addr) continue;
        
        if (ifa->ifa_addr->sa_family == AF_INET) {
            sa = (struct sockaddr_in *)ifa->ifa_addr;
            inet_ntop(AF_INET, &sa->sin_addr, ip_str, INET_ADDRSTRLEN);
            OSAL_DBG("  %s: %s", ifa->ifa_name, ip_str);
        }
    }
    freeifaddrs(ifap);
}

static const char* get_interface_ip(const char* iface_name) {
    static char ip_str[INET_ADDRSTRLEN] = {0};
    struct ifaddrs *ifap, *ifa;
    struct sockaddr_in *sa;
    memset(ip_str, 0, sizeof(ip_str));
    
    if (getifaddrs(&ifap) == -1) {
        perror("getifaddrs failed");
        return NULL;
    }

    for (ifa = ifap; ifa; ifa = ifa->ifa_next) {
        if (!ifa->ifa_addr) continue;
        
        if (strcmp(ifa->ifa_name, iface_name) == 0 &&
            ifa->ifa_addr->sa_family == AF_INET) {
            
            sa = (struct sockaddr_in *)ifa->ifa_addr;
            inet_ntop(AF_INET, &sa->sin_addr, ip_str, INET_ADDRSTRLEN);
            freeifaddrs(ifap);
            return ip_str;
        }
    }
    freeifaddrs(ifap);
    return NULL;
}

static const char* auto_detect_interface(char* iface_name, size_t max_len) 
{
    struct ifaddrs *ifap, *ifa;
    struct sockaddr_in *sa;
    static char ip_str[INET_ADDRSTRLEN] = {0}; 
    const char* default_ifaces = DEFAULT_IFACE_NAMES;
    char* iface_copy;
    char* token;
    memset(ip_str, 0, sizeof(ip_str));
    
    iface_copy = strdup(default_ifaces);
    if (iface_copy) {
        token = strtok(iface_copy, ",");
        while (token) {
            const char* ip = get_interface_ip(token);
            if (ip) {
                strncpy(iface_name, token, max_len - 1);
                iface_name[max_len - 1] = '\0';
                strncpy(ip_str, ip, INET_ADDRSTRLEN - 1);
                free(iface_copy);
                return ip_str;
            }
            token = strtok(NULL, ",");
        }
        free(iface_copy);
    }

    if (getifaddrs(&ifap) == -1) {
        perror("getifaddrs failed");
        return NULL;
    }

    for (ifa = ifap; ifa; ifa = ifa->ifa_next) {
        if (!ifa->ifa_addr) continue;
        
        if (ifa->ifa_addr->sa_family == AF_INET) {
            sa = (struct sockaddr_in *)ifa->ifa_addr;
            if (sa->sin_addr.s_addr != htonl(INADDR_LOOPBACK)) {
                inet_ntop(AF_INET, &sa->sin_addr, ip_str, INET_ADDRSTRLEN);
                strncpy(iface_name, ifa->ifa_name, max_len - 1);
                iface_name[max_len - 1] = '\0';
                freeifaddrs(ifap);
                return ip_str;
            }
        }
    }
    freeifaddrs(ifap);
    return NULL;
}

static void dns_update_ip(void)
{
    char iface_name[IFNAMSIZ] = {0};

    mdns_ip_addr = auto_detect_interface(iface_name,IFNAMSIZ);
}

static int dns_encode_name(const char *name, unsigned char *buffer, int max_len) 
{
    if (!name || !buffer || max_len <= 0) return -1;
    
    int offset = 0;
    const char *start = name;
    int label_len = 0;
    
    while (*name) {
        if (*name == '.') {
            if (label_len == 0 || label_len > 63) return -1;
            if (offset + label_len + 1 >= max_len) return -1;
            
            buffer[offset++] = (unsigned char)label_len;
            memcpy(buffer + offset, start, label_len);
            offset += label_len;
            
            start = name + 1;
            label_len = 0;
        } else {
            label_len++;
        }
        name++;
    }
    
    if (label_len > 63) return -1;
    if (offset + label_len + 1 >= max_len) return -1;
    
    buffer[offset++] = (unsigned char)label_len;
    memcpy(buffer + offset, start, label_len);
    offset += label_len;
    buffer[offset++] = 0;
    
    return offset;
}

static int dns_decode_name(const unsigned char *buffer, int buffer_len, int offset,
                   char *result, int max_result_len) 
{
    if (!buffer || !result || offset < 0 || buffer_len <= 0 || max_result_len <= 0) {
        return -1;
    }
    
    int result_len = 0;
    int jumped = 0;
    int current_offset = offset;
    int max_jumps = 5;
    int jumps = 0;
    
    result[0] = '\0';
    
    while (current_offset < buffer_len) {
        unsigned char len = buffer[current_offset];
        
        if ((len & 0xC0) == 0xC0) { 
            if (jumps >= max_jumps) {
                fprintf(stderr, "Too many name jumps\n");
                return -1;
            }
            if (current_offset + 1 >= buffer_len) return -1;
            
            int pointer = ((len & 0x3F) << 8) | buffer[current_offset + 1];
            current_offset = (jumped ? current_offset + 2 : pointer);
            jumped = 1;
            jumps++;
            continue;
        } else if (len == 0) {
            current_offset++;
            break;
        } else {
            current_offset++;
            if (current_offset + len > buffer_len) return -1;
            
            if (result_len > 0) {
                result[result_len++] = '.';
                if (result_len >= max_result_len) return -1;
            }
            
            if (result_len + len >= max_result_len) return -1;
            memcpy(result + result_len, buffer + current_offset, len);
            result_len += len;
            current_offset += len;
        }
    }
    
    result[result_len] = '\0';
    return jumped ? current_offset : current_offset;
}

static int create_mdns_socket( const char* ip_addr) 
{
    int sockfd;
    struct sockaddr_in addr;
    struct ip_mreq mreq;
    int reuse = 1;
    int ttl = 255;
    int loop = 1;
    struct in_addr if_ip;

    if (inet_pton(AF_INET, ip_addr, &if_ip) <= 0) {
        perror("Invalid IP address");
        return -1;
    }

    if ((sockfd = socket(AF_INET, SOCK_DGRAM, 0)) < 0) {
        perror("socket creation failed");
        return -1;
    }

    if (setsockopt(sockfd, SOL_SOCKET, SO_REUSEADDR, &reuse, sizeof(reuse)) < 0) {
        perror("setsockopt SO_REUSEADDR failed");
        close(sockfd);
        return -1;
    }

    memset(&addr, 0, sizeof(addr));
    addr.sin_family      = AF_INET;
    addr.sin_addr.s_addr = htonl(INADDR_ANY);
    addr.sin_port        = htons(MDNS_PORT);

    if (bind(sockfd, (struct sockaddr *)&addr, sizeof(addr)) < 0) {
        perror("bind failed");
        close(sockfd);
        return -1;
    }

    mreq.imr_multiaddr.s_addr = inet_addr(MDNS_GROUP);
    mreq.imr_interface.s_addr = if_ip.s_addr;
    
    if (setsockopt(sockfd, IPPROTO_IP, IP_ADD_MEMBERSHIP, &mreq, sizeof(mreq)) < 0) {
        perror("setsockopt IP_ADD_MEMBERSHIP failed");
        close(sockfd);
        return -1;
    }

    if (setsockopt(sockfd, IPPROTO_IP, IP_MULTICAST_IF, &if_ip, sizeof(if_ip)) < 0) {
        perror("setsockopt IP_MULTICAST_IF failed");
        close(sockfd);
        return -1;
    }

    if (setsockopt(sockfd, IPPROTO_IP, IP_MULTICAST_TTL, &ttl, sizeof(ttl)) < 0) {
        perror("setsockopt IP_MULTICAST_TTL failed");
        close(sockfd);
        return -1;
    }
    
    if (setsockopt(sockfd, IPPROTO_IP, IP_MULTICAST_LOOP, &loop, sizeof(loop)) < 0) {
        perror("setsockopt IP_MULTICAST_LOOP failed");
        close(sockfd);
        return -1;
    }

    return sockfd;
}

static void send_announcement(int sockfd, const char *ip_addr) 
{
    unsigned char buffer[BUFFER_SIZE];
    int offset = 0;
    int instance_ptr, host_ptr;

    dns_header header = {
        .id = htons(rand() % 0xFFFF),
        .flags = htons(0x8000 | 0x0400), 
        .qdcount = htons(0),
        .ancount = htons(3), 
        .nscount = htons(0),
        .arcount = htons(1)  
    };

    memcpy(buffer + offset, &header, sizeof(dns_header));
    offset += sizeof(dns_header);

    int name_len = dns_encode_name(SERVICE_TYPE, buffer + offset, BUFFER_SIZE - offset);
    if (name_len < 0) {
        fprintf(stderr, "Failed to encode service type\n");
        return;
    }
    offset += name_len;

    unsigned short type = htons(12);  
    unsigned short cls = htons(0x8001); 
    unsigned int ttl = htonl(TTL);
    memcpy(buffer + offset, &type, 2); offset += 2;
    memcpy(buffer + offset, &cls, 2); offset += 2;
    memcpy(buffer + offset, &ttl, 4); offset += 4;

    // PTR
    instance_ptr = offset + 2;
    unsigned char instance_data[256];
    int data_len = dns_encode_name(SERVICE_INSTANCE, instance_data, sizeof(instance_data));
    if (data_len < 0) return;
    unsigned short data_len_net = htons(data_len);
    memcpy(buffer + offset, &data_len_net, 2); offset += 2;
    memcpy(buffer + offset, instance_data, data_len); offset += data_len;

    // 2. SRV
    unsigned short name_compression = htons(0xC000 | instance_ptr);
    memcpy(buffer + offset, &name_compression, 2); offset += 2;

    type = htons(33);  // SRV record
    memcpy(buffer + offset, &type, 2); offset += 2;
    memcpy(buffer + offset, &cls, 2); offset += 2;
    memcpy(buffer + offset, &ttl, 4); offset += 4;

    // SRV data
    srv_record srv = {
        .priority = htons(0),
        .weight = htons(50),
        .port = htons(SERVICE_PORT)
    };
    
    unsigned char host_data[256];
    int host_len = dns_encode_name(SERVICE_HOST, host_data, sizeof(host_data));
    if (host_len < 0) return;
    
    data_len = sizeof(srv_record) + host_len;
    data_len_net = htons(data_len);
    memcpy(buffer + offset, &data_len_net, 2); offset += 2;
    memcpy(buffer + offset, &srv, sizeof(srv_record)); offset += sizeof(srv_record);
    memcpy(buffer + offset, host_data, host_len); offset += host_len;
    host_ptr = offset - host_len;

    // 3. TXT record
    name_compression = htons(0xC000 | instance_ptr); 
    memcpy(buffer + offset, &name_compression, 2); offset += 2;

    type = htons(16);  // TXT record
    memcpy(buffer + offset, &type, 2); offset += 2;
    memcpy(buffer + offset, &cls, 2); offset += 2;
    memcpy(buffer + offset, &ttl, 4); offset += 4;

    // TXT data
    unsigned char txt_data[256];
    int txt_len = strlen(TXT_RECORD);
    txt_data[0] = txt_len; 
    memcpy(txt_data + 1, TXT_RECORD, txt_len);
    data_len = txt_len + 1;
    data_len_net = htons(data_len);
    memcpy(buffer + offset, &data_len_net, 2); offset += 2;
    memcpy(buffer + offset, txt_data, data_len); offset += data_len;

    // 4. A
    name_compression = htons(0xC000 | host_ptr);
    memcpy(buffer + offset, &name_compression, 2); offset += 2;

    type = htons(1);
    memcpy(buffer + offset, &type, 2); offset += 2;
    memcpy(buffer + offset, &cls, 2); offset += 2;
    memcpy(buffer + offset, &ttl, 4); offset += 4;

    data_len_net = htons(4);
    memcpy(buffer + offset, &data_len_net, 2); offset += 2;
    unsigned int ip = inet_addr(ip_addr);
    memcpy(buffer + offset, &ip, 4); offset += 4;

    struct sockaddr_in dest_addr;
    memset(&dest_addr, 0, sizeof(dest_addr));
    dest_addr.sin_family = AF_INET;
    dest_addr.sin_addr.s_addr = inet_addr(MDNS_GROUP);
    dest_addr.sin_port = htons(MDNS_PORT);

    if (sendto(sockfd, buffer, offset, 0, (struct sockaddr *)&dest_addr, sizeof(dest_addr)) < 0) {
        perror("Announcement send failed");
    }else{
        OSAL_INFO("Announced service: %s at %s:%d", SERVICE_NAME, ip_addr, SERVICE_PORT);
    }
}

static void handle_query(int sockfd, unsigned char *buffer, int len,
                 struct sockaddr_in *client_addr, socklen_t client_len,
                 const char *ip_addr) 
{
    if (len < sizeof(dns_header)) return;

    dns_header *header = (dns_header *)buffer;
    unsigned short qdcount = ntohs(header->qdcount);

    if ((ntohs(header->flags) & 0x8000) != 0) return;

    int offset = sizeof(dns_header);
    for (int i = 0; i < qdcount && offset < len; i++) {
        char name[256];
        int new_offset = dns_decode_name(buffer, len, offset, name, sizeof(name));
        if (new_offset < 0) return;

        unsigned short qtype, qclass;
        memcpy(&qtype, buffer + new_offset, 2);
        memcpy(&qclass, buffer + new_offset + 2, 2);
        qtype = ntohs(qtype);
        qclass = ntohs(qclass);

        if (qtype == 12 && strcmp(name, SERVICE_TYPE) == 0) {
            OSAL_DBG("Received PTR query for %s from %s",  name, inet_ntoa(client_addr->sin_addr));
            send_announcement(sockfd, ip_addr);
        }else if (qtype == 1 && (strcmp(name, SERVICE_HOST) == 0 || strcmp(name, SERVICE_INSTANCE) == 0)) {
            OSAL_DBG("Received A query for %s from %s\n",name, inet_ntoa(client_addr->sin_addr));
            
            unsigned char resp[BUFFER_SIZE];
            int resp_offset = 0;
            
            dns_header resp_header = {
                .id = header->id,
                .flags = htons(0x8400), 
                .qdcount = htons(0),
                .ancount = htons(1),
                .nscount = htons(0),
                .arcount = htons(0)
            };
            memcpy(resp + resp_offset, &resp_header, sizeof(dns_header));
            resp_offset += sizeof(dns_header);

            int name_len = dns_encode_name(name, resp + resp_offset, BUFFER_SIZE - resp_offset);
            if (name_len < 0) return;
            resp_offset += name_len;

            unsigned short type   = htons(1);
            unsigned short cls    = htons(0x8001);
            unsigned int ttl      = htonl(TTL);
            unsigned short data_len = htons(4);
            
            memcpy(resp + resp_offset, &type, 2); resp_offset += 2;
            memcpy(resp + resp_offset, &cls, 2); resp_offset += 2;
            memcpy(resp + resp_offset, &ttl, 4); resp_offset += 4;
            memcpy(resp + resp_offset, &data_len, 2); resp_offset += 2;
            
            unsigned int ip = inet_addr(ip_addr);
            memcpy(resp + resp_offset, &ip, 4); resp_offset += 4;
            sendto(sockfd, resp, resp_offset, 0,(struct sockaddr *)client_addr, client_len);
        }
        offset = new_offset + 4;
    }
}

static void mdns_cb_on_recv(void* args, int fd)
{
    struct sockaddr_in client_addr;
    socklen_t client_len = sizeof(client_addr);
    unsigned char buffer[BUFFER_SIZE];

    int n = recvfrom(fd, buffer, BUFFER_SIZE, 0, 
                (struct sockaddr *)&client_addr, &client_len);
    
    if (n < 0) {
        perror("recvfrom failed");
        return;
    }

    dns_update_ip();
    if(mdns_ip_addr ==NULL){
        perror("ip adr failed");
        return;
    }
    handle_query(fd, buffer, n, &client_addr, client_len,mdns_ip_addr);
}

int mdns_start(void) 
{
    char iface_name[IFNAMSIZ] = {0};

    mdns_ip_addr = auto_detect_interface(iface_name,IFNAMSIZ);

    if (!mdns_ip_addr) {
        list_available_interfaces();
        return -1;
    }
    mdns_ep.fd      = create_mdns_socket(mdns_ip_addr);

    if(mdns_ep.fd < 0){
        return -1;
    }
    mdns_ep.cb_send = NULL;
    mdns_ep.cb_recv = mdns_cb_on_recv;
    mdns_ep.args    = NULL;

    osal_ep_bind(&mdns_ep);
    return 0;
}

