// #include <stdio.h>
// #include <string.h>
// #include <unistd.h>
#include <time.h>
#include <sys/time.h>
#include <an_common.h>
#include <stdint.h>
#include <signal.h>
#include <errno.h>
#include <zmq.h>
#define BATCH_SIZE 300           // 每批消息数量
#define QUEUE_HWM 1000000        // 队列高水位线
#define DEFAULT_MSG_SIZE 1260
// 消息类型定义
typedef struct {
    uint64_t sequence;    // 消息序号
    uint64_t timestamp;   // 发送时间戳
    char data[DEFAULT_MSG_SIZE];  // 消息数据
} bench_msg_t;

// 批量消息结构
typedef struct {
    bench_msg_t messages[BATCH_SIZE];
    size_t count;
} batch_msg_t;

// 统计信息结构体
typedef struct {
    uint64_t messages_sent;      // 发送的消息数
    uint64_t messages_received;  // 接收的消息数
    uint64_t messages_dropped;   // 丢弃的消息数
    uint64_t total_bytes;        // 总字节数
    double start_time;           // 开始时间
    double end_time;            // 结束时间
    double last_rate_time;      // 上次速率计算时间
    uint64_t last_msg_count;    // 上次消息计数
    double current_rate;        // 当前速率
} zmq_stats_t;

// 获取当前时间（毫秒）
double get_time_ms(void)
{
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec / 1000000.0;
}

void init_stats(zmq_stats_t *stats)
{
    memset(stats, 0, sizeof(zmq_stats_t));
    stats->start_time = get_time_ms();
}

static uint64_t g_total_msg;
void signal_proc(int signum)
{
    g_running = false;
    printf("send total:%d\n", g_total_msg);
}


// 打印统计信息
void print_stats(zmq_stats_t *stats, const char *role)
{
    stats->end_time = get_time_ms();
    double duration = (stats->end_time - stats->start_time) / 1000.0; // 转换为秒

    printf("\n=== %s 统计信息 ===\n", role);
    printf("运行时间: %.2f 秒\n", duration);
    printf("发送消息数: %lu\n", stats->messages_sent);
    printf("失败重发消息数: %lu\n", stats->messages_dropped);
    printf("总字节数: %lu\n", stats->total_bytes);
    printf("吞吐量: %.2f 消息/秒\n", stats->messages_sent / duration);
    printf("带宽: %.2f MB/s\n", (stats->total_bytes / duration) / (1024 * 1024));
}
#if 0
int main(int argc, char **argv)
{
    // void *context = zmq_ctx_new();
    // void *socket = zmq_socket(context, ZMQ_PUSH);

    // 创建发布者（绑定到 tcp://*:5555）
    ZmqPublisher *pub = zmq_publisher_create("ipc:///tmp/analyser.ipc");
    if (!pub) return 1;


    int i = 0;
    char *str_buf = "{\"timestamp\":\"2023-12-26T17:08:20.547976+0800\",\"flow_id\":219068809595778,\"in_iface\":\"ens33\",\"event_type\":\"http\",\"src_ip\":\"192.168.19.128\",\"src_port\":60904,\"dest_ip\":\"182.254.116.117\",\"dest_port\":80,\"proto\":\"TCP\",\"pkt_src\":\"wire/pcap\",\"_direction\":\"TOSERVER\",\"tx_id\":0,\"http\":{\"hostname\":\"182.254.116.117\",\"url\":\"/d?dn=b5690955b6b71535932666ccdb5c809112552cfc9c75b6c7&id=2&ttl=1&clientip=1&type=a\",\"http_user_agent\":\"axios/1.2.2\",\"http_content_type\":\"text/html\",\"http_method\":\"GET\",\"protocol\":\"HTTP/1.1\",\"status\":200,\"length\":80,\"request_headers\":[{\"name\":\"User-Agent\",\"value\":\"Wget/1.14 (linux-gnu)\"},{\"name\":\"Accept\",\"value\":\"*/*\"},{\"name\":\"Host\",\"value\":\"10.10.90.36\"},{\"name\":\"Connection\",\"value\":\"Keep-Alive\"}],\"response_headers\":[{\"name\":\"Date\",\"value\":\"Sun, 05 Dec 2021 09:34:01 GMT\"},{\"name\":\"Server\",\"value\":\"Apache/2.4.39 (Unix) OpenSSL/1.1.1b\"},{\"name\":\"Last-Modified\",\"value\":\"Sat, 04 Dec 2021 05:38:21 GMT\"},{\"name\":\"ETag\",\"value\":\"\"202-5d24b6e738d40\"\"},{\"name\":\"Accept-Ranges\",\"value\":\"bytes\"},{\"name\":\"Content-Length\",\"value\":\"514\"},{\"name\":\"Vary\",\"value\":\"Accept-Encoding\"},{\"name\":\"Keep-Alive\",\"value\":\"timeout=65, max=64\"},{\"name\":\"Connection\",\"value\":\"Keep-Alive\"}],\"_TTIT\":3112010}}";

    int send_rate = 1;  // 默认1次/秒
    if (argc > 1) send_rate = atoi(argv[1]);
    signal(SIGINT, signal_proc);
    struct timespec ts;
    //int interval_ns = 1000000000 / send_rate;
    g_running = true;
    while (g_running && ++g_total_msg) {
        //clock_gettime(CLOCK_MONOTONIC, &ts);
        //printf("Sending: %d\n", i);
        zmq_publisher_send(pub, str_buf, strlen(str_buf));
        if (send_rate) {
            usleep(send_rate);
        }
    }

    // 清理资源
    // zmq_close(socket);
    // zmq_ctx_destroy(context);

    // 打印最终统计信息
    //print_stats(&stats, "客户端");
    return 0;
}
#endif
int main(int argc, char *argv[])
{
    void *context = zmq_ctx_new();
    void *socket = zmq_socket(context, ZMQ_PUSH);
    if (!socket) {
        perror("创建socket失败");
        return 1;
    }

    // 设置高性能选项
    int hwm = 1000000;  // 高水位线
    zmq_setsockopt(socket, ZMQ_SNDHWM, &hwm, sizeof(hwm));
    // 设置接收超时
    int timeout = 300;
    zmq_setsockopt(socket, ZMQ_RCVTIMEO, &timeout, sizeof(timeout));

    // int buf_size = 300*1024*1024;
    // zmq_setsockopt(socket, ZMQ_SNDBUF, &buf_size, sizeof(buf_size));

    // 设置TCP保活
    // int keepalive = 1;
    // zmq_setsockopt(socket, ZMQ_TCP_KEEPALIVE, &keepalive, sizeof(keepalive));
    // int keepalive_idle = 60;
    // zmq_setsockopt(socket, ZMQ_TCP_KEEPALIVE_IDLE, &keepalive_idle, sizeof(keepalive_idle));

    // 连接到服务器
    //char endpoint[32];
    //snprintf(endpoint, sizeof(endpoint), "tcp://localhost:%s", DEFAULT_PORT);
    char *endpoint = "ipc:///tmp/risk";
    //char *endpoint = "tcp://localhost:5555";
    if (zmq_connect(socket, endpoint) != 0) {
        printf("连接服务器失败: %s\n", zmq_strerror(errno));
        zmq_close(socket);
        zmq_ctx_destroy(context);
        return 1;
    }
    uint64_t msg_count = 5000000;
    if (argc > 1) {
        msg_count = atoi(argv[1]);
    }

    printf("客户端已连接到服务器 %s\n", endpoint);

    zmq_stats_t stats;
    init_stats(&stats);

    // 准备发送的消息
    // bench_msg_t msg;
    // memset(&msg, 0, sizeof(bench_msg_t));
    //strcpy(msg.data,
    char *smsg =
    "{\"timestamp\":\"2023-12-26T17:08:20.547976+0800\",\"flow_id\":219068809595778,\"in_iface\":\"ens33\",\"event_type\":\"http\","
    "\"src_ip\":\"192.168.19.128\",\"src_port\":60904,\"dest_ip\":\"182.254.116.117\",\"dest_port\":80,\"proto\":\"TCP\",\"pkt_src\":\"wire/pcap\","
    "\"_direction\":\"TOSERVER\",\"tx_id\":0,\"url\":\"/d?dn=b5690955b6b71535932666ccdb5c809112552cfc9c75b6c7&id=2&ttl=1&clientip=1&type=a\","
    "\"domain\":\"Accept\",\"cookies\":\"12345678\", \"http\":{\"hostname\":\"182.254.116.117\",\"http_user_agent\":\"axios/1.2.2\","
    "\"http_content_type\":\"text/html\",\"http_method\":\"GET\",\"protocol\":\"HTTP/1.1\",\"status\":200,\"length\":80,"
    "\"request_headers\":[{\"name\":\"User-Agent\",\"value\":\"Wget/1.14 (linux-gnu)\"},{\"name\":\"Accept\",\"value\":\"*/*\"},"
    "{\"name\":\"Host\",\"value\":\"10.10.90.36\"},{\"name\":\"Connection\",\"value\":\"Keep-Alive\"}],"
    "\"response_headers\":[{\"name\":\"Date\",\"value\":\"Sun, 05 Dec 2021 09:34:01 GMT\"},{\"name\":\"Server\",\"value\":\"Apache/2.4.39 (Unix) OpenSSL/1.1.1b\"},"
    "{\"name\":\"Last-Modified\",\"value\":\"Sat, 04 Dec 2021 05:38:21 GMT\"},{\"name\":\"ETag\",\"value\":\"202-5d24b6e738d40\"},"
    "{\"name\":\"Accept-Ranges\",\"value\":\"bytes\"},{\"name\":\"Content-Length\",\"value\":\"514\"},{\"name\":\"Vary\",\"value\":\"Accept-Encoding\"},"
    "{\"name\":\"Keep-Alive\",\"value\":\"timeout=65, max=64\"},{\"name\":\"Connection\",\"value\":\"Keep-Alive\"}],\"_TTIT\":3112010}}";
     
    int len = strlen(smsg);
    // 发送指定数量的消息
    uint64_t i = 0;
    while (i < msg_count) {
        // msg.sequence = i;
        // msg.timestamp = (uint64_t)(get_time_ms() * 1000); // 微秒级时间戳

        // // 填充一些测试数据
        // snprintf(msg.data, sizeof(msg.data), "Test message %lu", i);

        int rc = zmq_send(socket, smsg, len, ZMQ_DONTWAIT);
        if (rc == len) {
            ++i;
            //update_stats(&stats, true, false, sizeof(bench_msg_t));
            ATOMIC_INC(stats.messages_sent);
            // 每100000条消息打印一次进度
            if (stats.messages_sent % 100000 == 0) {
                printf("已发送 %lu 条消息\n", stats.messages_sent);
            }
        } else if (rc == -1) {
            if (errno == EAGAIN) {
                // 发送队列已满，消息被丢弃
                //update_stats(&stats, true, true, sizeof(bench_msg_t));
                ATOMIC_INC(stats.messages_dropped);
                usleep(10);
                //printf("警告：消息 %lu 被丢弃（发送队列已满）\n", i);
            } else {
                perror("发送消息错误");
                break;
            }
        }
    }

    // 等待所有消息发送完成
    printf("等待所有消息发送完成...\n");
    zmq_sleep(1);  // 等待1秒确保所有消息都被处理

    // 清理资源
    zmq_close(socket);
    zmq_ctx_destroy(context);

    // 打印最终统计信息
    print_stats(&stats, "客户端");

    return 0;
}
