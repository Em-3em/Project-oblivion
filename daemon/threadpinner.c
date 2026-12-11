#define _GNU_SOURCE
#include <ctype.h>
#include <dirent.h>
#include <errno.h>
#include <sched.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/types.h>
#include <time.h>
#include <unistd.h>
#include <limits.h>

#define MAXCPU 256
#define MAXPOL 64
#define MAXTASK 2048

typedef struct { unsigned long long cpus; long long freq; } cluster_t;
static char root[PATH_MAX] = "";
static int dry = 0, plan_only = 0, sample_ms = 1200;
static void pathcat(char *o,size_t n,const char *p){snprintf(o,n,"%s%s",root,p);}
static int readstr(const char *p,char *b,size_t n){FILE*f=fopen(p,"r");if(!f)return 0;int ok=fgets(b,(int)n,f)!=NULL;fclose(f);if(ok){b[strcspn(b,"\r\n")]=0;}return ok;}
static long readlong(const char*p,long d){char b[128];if(!readstr(p,b,sizeof b))return d;char*e;long v=strtol(b,&e,10);return e==b?d:v;}
static int hascpu(unsigned long long m,int c){return c>=0&&c<64?!!(m&(1ULL<<c)):0;}
static unsigned long long parse_list(const char*s){unsigned long long m=0;while(*s){while(*s&&(isspace((unsigned char)*s)||*s==','))s++;if(!*s)break;if(!isdigit((unsigned char)*s)){s++;continue;}char*e;long a=strtol(s,&e,10);long z=a;s=e;if(*s=='-'){z=strtol(s+1,&e,10);if(e==s+1)z=a;else s=e;}if(z<a){long t=a;a=z;z=t;}for(long i=a;i<=z&&i<64;i++)if(i>=0)m|=1ULL<<i;}return m;}
static unsigned long long read_mask(const char*p,unsigned long long fallback){char b[512];return readstr(p,b,sizeof b)?parse_list(b):fallback;}
static int cpu_part(int cpu){char p[PATH_MAX],line[256];pathcat(p,sizeof p,"/proc/cpuinfo");FILE*f=fopen(p,"r");if(!f)return -1;int cur=-1,part=-1;while(fgets(line,sizeof line,f)){if(!strncmp(line,"processor",9)){char*q=strchr(line,':');cur=q?atoi(q+1):-1;}else if(cur==cpu&&!strncmp(line,"CPU part",8)){char*q=strchr(line,':');if(q)part=(int)strtol(q+1,NULL,0);break;}}fclose(f);return part;}
static int is_little_part(int p){return p==0xd03||p==0xd04||p==0xd05||p==0xd46||p==0xd80;}
static int add_cluster(cluster_t*c,int*n,unsigned long long m,long long f){if(!m)return 1;for(int i=0;i<*n;i++)if(c[i].cpus==m){if(f>c[i].freq)c[i].freq=f;return 1;}if(*n>=MAXPOL)return 0;c[*n]=(cluster_t){m,f};(*n)++;return 1;}
static void sort_clusters(cluster_t*c,int n){for(int i=0;i<n;i++)for(int j=i+1;j<n;j++)if(c[j].freq>c[i].freq){cluster_t t=c[i];c[i]=c[j];c[j]=t;}}
static unsigned long long online_mask(void){char p[PATH_MAX];pathcat(p,sizeof p,"/sys/devices/system/cpu/online");return read_mask(p,~0ULL);}
static int topology(cluster_t*c,int*n,unsigned long long*perf,unsigned long long*mainm,unsigned long long*workers){char p[PATH_MAX],dpath[PATH_MAX];DIR*d;struct dirent*e;unsigned long long online=online_mask(), little=0, all=0;long long minf=LLONG_MAX,maxf=0;int known=0;
 pathcat(dpath,sizeof dpath,"/sys/devices/system/cpu/cpufreq");d=opendir(dpath);if(d){while((e=readdir(d))){if(strncmp(e->d_name,"policy",6))continue;char fpath[PATH_MAX],b[512];snprintf(fpath,sizeof fpath,"%s/%s/related_cpus",dpath,e->d_name);if(!readstr(fpath,b,sizeof b))snprintf(fpath,sizeof fpath,"%s/%s/affected_cpus",dpath,e->d_name);unsigned long long m=read_mask(fpath,0)&online;if(!m)continue;snprintf(fpath,sizeof fpath,"%s/%s/cpuinfo_max_freq",dpath,e->d_name);long f=readlong(fpath,0);add_cluster(c,n,m,f);if(f>maxf)maxf=f;if(f<minf)minf=f;all|=m;}closedir(d);}
 if(!*n){for(int i=0;i<MAXCPU&&i<64;i++){if(!hascpu(online,i))continue;snprintf(p,sizeof p,"/sys/devices/system/cpu/cpu%d/cpufreq/cpuinfo_max_freq",i);long f=readlong(p,0);if(!f)continue;add_cluster(c,n,1ULL<<i,f);if(f>maxf)maxf=f;if(f<minf)minf=f;all|=1ULL<<i;}}
 if(!*n)return 0;
 sort_clusters(c,*n);
 /* CPU part is preferred; frequency fallback only when architecture data is absent. */
 unsigned long long unknown=0;
 for(int i=0;i<64;i++)if(hascpu(all,i)){int part=cpu_part(i);if(part>=0){known++;if(is_little_part(part))little|=1ULL<<i;}else unknown|=1ULL<<i;}
 if(maxf>minf){for(int i=0;i<*n;i++)if(c[i].freq==minf)little|=(known?c[i].cpus&unknown:c[i].cpus);}
 *perf=all&~little;
 if(!*perf)return 0;
 /* Homogeneous layouts are intentionally left untouched. */
 if(*n==1 || c[0].freq==c[*n-1].freq)return 0;
 unsigned long long fastest=c[0].cpus&*perf;
 if(__builtin_popcountll(fastest)>=2)*mainm=fastest;
 else if(*n>=2)*mainm=fastest|(c[1].cpus&*perf);
 else *mainm=fastest;
 *workers=*perf;
 if(__builtin_popcountll(*perf)<=2)*workers=0;
 return 1;
}
static int read_stat(const char*path,unsigned long long*ut,unsigned long long*st,char*comm,size_t cn){char b[4096];if(!readstr(path,b,sizeof b))return 0;char*r=strrchr(b,')');if(!r)return 0;*r=0;char*l=strchr(b,'(');if(l&&comm){l++;snprintf(comm,cn,"%s",l);}char*save=NULL,*tok=strtok_r(r+2," ",&save);int field=3;unsigned long long u=0,s=0;while(tok){if(field==14)u=strtoull(tok,NULL,10);if(field==15){s=strtoull(tok,NULL,10);break;}field++;tok=strtok_r(NULL," ",&save);}if(field<15)return 0;*ut=u;*st=s;return 1;}
static int engine_match(const char*e,const char*c){if(!strcmp(e,"Unity"))return strstr(c,"Unity")||strstr(c,"Worker")||strstr(c,"Gfx");if(!strcmp(e,"Unreal"))return strstr(c,"GameThread")||strstr(c,"RenderThread")||strstr(c,"RHI")||strstr(c,"TaskGraph");if(!strcmp(e,"Cocos"))return strstr(c,"GLThread")||strstr(c,"Cocos");if(!strcmp(e,"Godot"))return strstr(c,"Godot")||strstr(c,"Render");return 0;}
static void showmask(const char*n,unsigned long long m){printf("%s=",n);if(!m){puts("-");return;}int first=1;for(int i=0;i<64;i++)if(hascpu(m,i)){printf("%s%d",first?"":",",i);first=0;}puts("");}
int main(int ac,char**av){long pid=0;char engine[32]="Native";for(int i=1;i<ac;i++){if(!strcmp(av[i],"--root")&&i+1<ac)snprintf(root,sizeof root,"%s",av[++i]);else if(!strcmp(av[i],"--pid")&&i+1<ac)pid=atol(av[++i]);else if(!strcmp(av[i],"--engine")&&i+1<ac)snprintf(engine,sizeof engine,"%s",av[++i]);else if(!strcmp(av[i],"--dry-run"))dry=1;else if(!strcmp(av[i],"--plan"))plan_only=1;else if(!strcmp(av[i],"--sample-ms")&&i+1<ac)sample_ms=atoi(av[++i]);else{fprintf(stderr,"usage: %s --pid PID --engine Unity|Unreal|Cocos|Godot [--dry-run|--plan] [--root DIR]\n",av[0]);return 2;}}
 cluster_t cl[MAXPOL]={0};int nc=0;unsigned long long perf=0,mainm=0,workers=0;if(!topology(cl,&nc,&perf,&mainm,&workers)){puts("pinning=disabled (homogeneous/unknown topology)");return 0;}
 if(pid>0){char statusp[PATH_MAX],line[512];char statusrel[64];snprintf(statusrel,sizeof statusrel,"/proc/%ld/status",pid);pathcat(statusp,sizeof statusp,statusrel);FILE*sf=fopen(statusp,"r");if(sf){while(fgets(line,sizeof line,sf)){if(!strncmp(line,"Cpus_allowed_list:",18)){char*q=line+18;while(isspace((unsigned char)*q))q++;unsigned long long allowed=parse_list(q);perf&=allowed;mainm&=allowed;workers&=allowed;break;}}fclose(sf);}}
 showmask("performance",perf);showmask("main_render",mainm);showmask("workers",workers);if(plan_only)return 0;if(pid<=0)return 2;
 char base[PATH_MAX],taskpath[PATH_MAX];snprintf(base,sizeof base,"/proc/%ld/task",pid);pathcat(taskpath,sizeof taskpath,base);DIR*d=opendir(taskpath);if(!d)return 1;typedef struct{pid_t tid;unsigned long long a,b;char comm[128];} task_t;task_t t[MAXTASK];int nt=0;struct dirent*de;while((de=readdir(d))&&nt<MAXTASK){if(!isdigit((unsigned char)de->d_name[0]))continue;char sp[PATH_MAX],cp[PATH_MAX];snprintf(sp,sizeof sp,"%s/%s/stat",taskpath,de->d_name);snprintf(cp,sizeof cp,"%s/%s/comm",taskpath,de->d_name);task_t*x=&t[nt];if(read_stat(sp,&x->a,&x->b,x->comm,sizeof x->comm)){x->tid=atoi(de->d_name);readstr(cp,x->comm,sizeof x->comm);nt++;}}closedir(d);struct timespec ts={sample_ms/1000,(sample_ms%1000)*1000000L};nanosleep(&ts,NULL);int applied=0;for(int i=0;i<nt;i++){char sp[PATH_MAX],cp[PATH_MAX];snprintf(sp,sizeof sp,"%s/%d/stat",taskpath,t[i].tid);snprintf(cp,sizeof cp,"%s/%d/comm",taskpath,t[i].tid);unsigned long long u2,s2;char comm[128]="";if(!read_stat(sp,&u2,&s2,comm,sizeof comm))continue;readstr(cp,comm,sizeof comm);unsigned long long delta=(u2+s2)-(t[i].a+t[i].b);long hz=sysconf(_SC_CLK_TCK);unsigned long long min_ticks=(unsigned long long)(sample_ms*(hz>0?hz:100)/20000);if(min_ticks<1)min_ticks=1;if(!engine_match(engine,comm)||delta<min_ticks)continue;unsigned long long mask=(strstr(comm,"Worker")||strstr(comm,"TaskGraph"))?workers:mainm;if(!mask)continue;cpu_set_t set;CPU_ZERO(&set);for(int c=0;c<64;c++)if(hascpu(mask,c))CPU_SET(c,&set);if(!dry&&sched_setaffinity(t[i].tid,sizeof set,&set)==0)applied++;else if(dry){printf("tid=%d comm=%s class=%s\n",t[i].tid,comm,mask==workers?"workers":"main_render");applied++;}}
printf("threads_selected=%d\n",applied);return 0;}
