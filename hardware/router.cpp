// SPDX-License-Identifier: CERN-OHL-S-2.0
// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// Negotiated-congestion grid router, 2 signal layers (F,B) + planes for nets flagged "plane". mm, 0.1 grid.
#include <bits/stdc++.h>
using namespace std; typedef vector<float> VF; typedef vector<int> VI;
const double G=0.1; double CLR=0.2, HV=0.3; double HW[2]={0.1,0.3};   // signal 0.2, power 0.6, via 0.6
double X1,Y1,X2,Y2; int W,H; struct Pad{int n,l;double a,b,c,d;}; vector<Pad> P; vector<string> nm; VI wide,plane;
inline int id(int x,int y){return y*W+x;}
double dr(const Pad&p,double x,double y){double dx=max({p.a-x,0.0,x-p.c}),dy=max({p.b-y,0.0,y-p.d});return hypot(dx,dy);}
const int NL=2; VI ft[2][3],fv; // owner: -1 free, -2 blocked, else net
VF oT[2][3],oV,hT[3],hV; // occupancy counts (by class, layer), via
vector<pair<int,int>> D[40]; // disks
const vector<pair<int,int>>& disk(double r){static map<int,vector<pair<int,int>>> m;int k=lround(r*1000);auto&v=m[k];if(v.empty()){int R=ceil(r/G);for(int y=-R;y<=R;y++)for(int x=-R;x<=R;x++)if(hypot(x,y)*G<r-1e-6)v.push_back({x,y});}return v;}
struct Route{vector<array<int,3>> cells; VI vias; vector<vector<array<int,3>>> paths;};
void stamp(VF&o,set<int>&s){}
void apply(Route&r,int net,float sg){
  int cl=wide[net];
  auto ad=[&](VF&o,vector<pair<int,int>> pts,double rad){ // unique cells
    static vector<int> mark; static int tick=0; if(mark.empty())mark.assign(W*H,0); tick++;
    auto&dk=disk(rad); for(auto&q:pts)for(auto&d:dk){int x=q.first+d.first,y=q.second+d.second;if(x<0||y<0||x>=W||y>=H)continue;int i=id(x,y);if(mark[i]!=tick){mark[i]=tick;o[i]+=sg;}}};
  vector<pair<int,int>> t[3],v; for(auto&c:r.cells)t[c[0]].push_back({c[1],c[2]}); for(int i:r.vias)v.push_back({i%W,i/W});
  for(int c=0;c<2;c++)for(int l=0;l<NL;l++){ad(oT[c][l],t[l],HW[c]+HW[cl]+CLR);ad(oT[c][l],v,HW[c]+HV+CLR);}
  for(int l=0;l<NL;l++)ad(oV,t[l],HV+HW[cl]+CLR); ad(oV,v,2*HV+CLR);
}
int main(int argc,char**argv){
  int seed=argc>1?atoi(argv[1]):1, iters=argc>2?atoi(argv[2]):80; mt19937 rng(seed); if(argc>3)CLR=atof(argv[3]); if(argc>4)HW[1]=atof(argv[4]);
  int n; cin>>X1>>Y1>>X2>>Y2>>n; wide.resize(n);plane.resize(n);nm.resize(n); for(int i=0;i<n;i++)cin>>wide[i]>>plane[i]>>nm[i];
  int m;cin>>m;P.resize(m);for(auto&p:P)cin>>p.n>>p.l>>p.a>>p.b>>p.c>>p.d;
  W=lround((X2-X1)/G)+1;H=lround((Y2-Y1)/G)+1;int N=W*H;
  for(int c=0;c<2;c++)for(int l=0;l<NL;l++){ft[c][l].assign(N,-1);oT[c][l].assign(N,0);} fv.assign(N,-1);oV.assign(N,0);hV.assign(N,0);for(int l=0;l<NL;l++)hT[l].assign(N,0);
  for(int y=0;y<H;y++)for(int x=0;x<W;x++){double px=X1+x*G,py=Y1+y*G;int i=id(x,y);double e=min({px-X1,X2-px,py-Y1,Y2-py});
    for(int c=0;c<2;c++)for(int l=0;l<NL;l++)if(e<0.52+HW[c])ft[c][l][i]=-2; if(e<0.52+HV)fv[i]=-2;}
  for(auto&p:P){int x0=max(0,(int)((p.a-X1)/G)-12),x1=min(W-1,(int)((p.c-X1)/G)+12),y0=max(0,(int)((p.b-Y1)/G)-12),y1=min(H-1,(int)((p.d-Y1)/G)+12);
    for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){double d=dr(p,X1+x*G,Y1+y*G);int i=id(x,y);
      for(int c=0;c<2;c++)for(int l=0;l<NL;l++)if((p.l==2||p.l==l)&&d<HW[c]+CLR){int&f=ft[c][l][i];if(f==-1)f=p.n;else if(f!=p.n)f=-2;}
      if(d<HV+0.1)fv[i]=-2; else if(d<HV+CLR){int&f=fv[i];if(f==-1)f=p.n;else if(f!=p.n)f=-2;}}}
  // nets
  vector<VI> np(n);for(int i=0;i<m;i++)if(P[i].n>=0)np[P[i].n].push_back(i);
  struct Job{int net;VI pads;};vector<Job> J;
  for(int k=0;k<n;k++){ if(plane[k]){for(int p:np[k])if(P[p].l!=2)J.push_back({k,{p}});} else if(np[k].size()>1)J.push_back({k,np[k]}); }
  auto len=[&](Job&j){double a=1e9,b=1e9,c=-1e9,d=-1e9;for(int p:j.pads){a=min(a,P[p].a);c=max(c,P[p].c);b=min(b,P[p].b);d=max(d,P[p].d);}return c-a+d-b;};
  sort(J.begin(),J.end(),[&](Job&a,Job&b){return len(a)<len(b);});
  vector<Route> R(J.size()); vector<char> has(J.size(),0);
  auto padcells=[&](int p){vector<int> v;for(int l=0;l<NL;l++)if(P[p].l==2||P[p].l==l){double s=.12;for(int y=max(0.0,ceil((P[p].b+s-Y1)/G));y<=(P[p].d-s-Y1)/G;y++)for(int x=max(0.0,ceil((P[p].a+s-X1)/G));x<=(P[p].c-s-X1)/G;x++){double cx=(P[p].a+P[p].c)/2,cy=(P[p].b+P[p].d)/2; double ax=P[p].c-P[p].a>1.7? .5*(P[p].c-P[p].a)-.3:.16, ay=P[p].d-P[p].b>1.7?.5*(P[p].d-P[p].b)-.3:.16; if(fabs(X1+x*G-cx)<=ax&&fabs(Y1+y*G-cy)<=ay)v.push_back(l*N+id(x,y));}}return v;};
  VF dist(NL*N);VI par(NL*N),stamp_(NL*N,0),tgt(NL*N,0);int tick=0,tt=0; double pres=0.5; int bad=0;
  int dx[8]={1,-1,0,0,1,1,-1,-1},dy[8]={0,0,1,-1,1,-1,1,-1};
  for(int it=0;it<iters;it++){
    int rer=0,fail=0;
    vector<int> ord(J.size());iota(ord.begin(),ord.end(),0); if(it>0)shuffle(ord.begin(),ord.end(),rng);
    for(int ji:ord){ auto&j=J[ji];int c=wide[j.net];
      if(has[ji]&&it>0){ apply(R[ji],j.net,-1); // own removed
        bool cf=false; for(auto&q:R[ji].cells)if(oT[c][q[0]][id(q[1],q[2])]>0){cf=true;break;} if(!cf)for(int v:R[ji].vias)if(oV[v]>0){cf=true;break;}
        // conflicts with same net's other plane jobs are ok-ish but avoided
        if(!cf){apply(R[ji],j.net,1);continue;} }
      rer++; Route r; has[ji]=0;
      set<int> srcset; for(int q:padcells(j.pads[0]))srcset.insert(q); set<int> left(j.pads.begin()+1,j.pads.end()); bool pl=plane[j.net]; bool ok=true;
      map<int,int> cellpad; 
      auto tcost=[&](int l,int i)->float{int f=ft[c][l][i];if(f!=-1&&f!=j.net)return -1;return (l==2?1.35f:1.f)+hT[l][i]+pres*oT[c][l][i]*6;};
      auto vcost=[&](int i)->float{int f=fv[i];if(f!=-1&&f!=j.net)return -1; for(int l=0;l<NL;l++){int g=ft[c][l][i];if(g!=-1&&g!=j.net)return -1;}return 14+hV[i]+pres*oV[i]*14;};
      while(ok&&(pl||!left.empty())){
        tick++;tt++; cellpad.clear(); for(int p:left)for(int q:padcells(p)){cellpad[q]=p;tgt[q]=tt;}
        double bx0=1e9,bx1=-1e9,by0=1e9,by1=-1e9; 
        typedef pair<float,int> FI;priority_queue<FI,vector<FI>,greater<FI>> pq;
        auto h=[&](int q)->float{ if(pl)return 0; int i=q%N;int x=i%W,y=i/W;float b=1e9;for(int p:left){double ddx=max({(P[p].a-X1)/G-x,0.0,x-(P[p].c-X1)/G}),ddy=max({(P[p].b-Y1)/G-y,0.0,y-(P[p].d-Y1)/G});float v=max(ddx,ddy)+.414*min(ddx,ddy);b=min(b,v);}return b;};
        for(int q:srcset){dist[q]=0;stamp_[q]=tick;par[q]=-1;pq.push({h(q),q});}
        int end=-1;
        while(!pq.empty()){auto [f,q]=pq.top();pq.pop();if(f>dist[q]+h(q)+1e-3)continue;int l=q/N,i=q%N,x=i%W,y=i/W;
          if(!pl&&tgt[q]==tt){end=q;break;}
          if(pl&&q>=0&&par[q]>=0&&par[q]/N!=l){end=q;break;}
          int pd=-1; if(par[q]>=0&&par[q]/N==l){pd=q-par[q];}
          for(int d=0;d<8;d++){int nx=x+dx[d],ny=y+dy[d];if(nx<0||ny<0||nx>=W||ny>=H)continue;int ni=id(nx,ny);float tc=tcost(l,ni);if(tc<0)continue;int nq=l*N+ni;
            float step=d<4?1:1.414;float nd=dist[q]+step*tc+(pd!=-1&&pd!=nq-q?0.6f:0.f);
            if(stamp_[nq]!=tick||nd<dist[nq]-1e-4){stamp_[nq]=tick;dist[nq]=nd;par[nq]=q;pq.push({nd+h(nq),nq});}}
          float vc=vcost(i);if(vc>=0)for(int nl=0;nl<NL;nl++)if(nl!=l){int nq=nl*N+i;float nd=dist[q]+vc;if(stamp_[nq]!=tick||nd<dist[nq]-1e-4){stamp_[nq]=tick;dist[nq]=nd;par[nq]=q;pq.push({nd+h(nq),nq});}}
        }
        if(end<0){ok=false;fail++;if(it==0||it==iters-1)cerr<<"FAIL "<<nm[j.net]<<"\n";break;}
        vector<array<int,3>> path; for(int q=end;q>=0;q=par[q]){int i=q%N;path.push_back({q/N,i%W,i/W});}
        if(pl)path.erase(path.begin()), r.vias.push_back(end%N);
        for(size_t k=0;k<path.size();k++){r.cells.push_back(path[k]);srcset.insert(path[k][0]*N+id(path[k][1],path[k][2]));if(k&&path[k][0]!=path[k-1][0])r.vias.push_back(id(path[k][1],path[k][2]));}
        r.paths.push_back(path); if(pl)break; int hp=cellpad[end];left.erase(hp);for(int q:padcells(hp))srcset.insert(q);
      }
      if(ok){R[ji]=r;has[ji]=1;apply(R[ji],j.net,1);}
    }
    // conflicts & history
    bad=0; for(size_t ji=0;ji<J.size();ji++)if(has[ji]){int c=wide[J[ji].net];apply(R[ji],J[ji].net,-1);bool cf=false;for(auto&q:R[ji].cells){int i=id(q[1],q[2]);if(oT[c][q[0]][i]>0){cf=true;hT[q[0]][i]+=0.6;}}for(int v:R[ji].vias)if(oV[v]>0){cf=true;hV[v]+=6;}apply(R[ji],J[ji].net,1);bad+=cf;if(cf&&it==iters-1)cerr<<"CONFLICT "<<nm[J[ji].net]<<"\n";}
    if(it%50==0)cerr<<"it "<<it<<" rerouted "<<rer<<" fail "<<fail<<" conflicts "<<bad<<"\n"; pres=min(pres*1.03,8.0);
    if(!bad&&!fail){cerr<<"DONE at "<<it<<"\n";break;}
  }
  for(size_t ji=0;ji<J.size();ji++)if(has[ji]){int net=J[ji].net;for(auto&p:R[ji].paths){size_t k=0;while(k+1<p.size()){if(p[k+1][0]!=p[k][0]){k++;continue;}size_t e=k+1;int ax=p[e][1]-p[k][1],ay=p[e][2]-p[k][2];while(e+1<p.size()&&p[e+1][0]==p[e][0]&&p[e+1][1]-p[e][1]==ax&&p[e+1][2]-p[e][2]==ay)e++;
      printf("T %s %d %.2f %.2f %.2f %.2f %.2f\n",nm[net].c_str(),p[k][0],X1+p[k][1]*G,Y1+p[k][2]*G,X1+p[e][1]*G,Y1+p[e][2]*G,HW[wide[net]]*2);k=e;}}
    set<int> vs(R[ji].vias.begin(),R[ji].vias.end());for(int v:vs)printf("V %s %.2f %.2f\n",nm[net].c_str(),X1+(v%W)*G,Y1+(v/W)*G);}
}
