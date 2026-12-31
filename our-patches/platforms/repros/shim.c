#define _GNU_SOURCE
#include <sys/socket.h>
#include <errno.h>
#include <sys/uio.h>
#include <stdlib.h>
static int n;
ssize_t sendto(int s,const void*b,size_t l,int f,const struct sockaddr*a,socklen_t al){ n++; if(n<=2){errno=EAGAIN;return -1;} return sendmsg(s,&(struct msghdr){.msg_name=(void*)a,.msg_namelen=al,.msg_iov=&(struct iovec){(void*)b,l},.msg_iovlen=1},f);}
ssize_t send(int s,const void*b,size_t l,int f){return sendto(s,b,l,f,0,0);}
