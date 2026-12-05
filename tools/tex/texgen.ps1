param([string]$outDir)
# Texturas originais do projeto (aurora em cortina, vortice de nuvens) geradas proceduralmente.
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Drawing;
using System.Drawing.Imaging;
public static class TexGen {
  static double Hash(int x,int y,int s){ unchecked { uint h=(uint)(x*374761393 + y*668265263 + s*1274126177); h=(h^(h>>13))*1274126177; h^=h>>16; return (h&0xFFFFFF)/16777215.0; } }
  static double Sm(double t){ return t*t*(3-2*t); }
  static double Noise(double x,double y,int s,int wrap){
    int xi=(int)Math.Floor(x), yi=(int)Math.Floor(y); double fx=x-xi, fy=y-yi;
    int x0=wrap>0?((xi%wrap)+wrap)%wrap:xi, x1=wrap>0?(((xi+1)%wrap)+wrap)%wrap:xi+1;
    double a=Hash(x0,yi,s), b=Hash(x1,yi,s), c=Hash(x0,yi+1,s), d=Hash(x1,yi+1,s);
    double u=Sm(fx), v=Sm(fy); return a+(b-a)*u+(c-a)*v+(a-b-c+d)*u*v;
  }
  static double Fbm(double x,double y,int s,int oct,int wrap){ double t=0,a=0.5,f=1,n=0; for(int i=0;i<oct;i++){ t+=a*Noise(x*f,y*f,s+i*31,wrap>0?wrap*(int)f:0); n+=a; a*=0.5; f*=2; } return t/n; }
  static int B(double v){ return (int)Math.Max(0,Math.Min(255,Math.Round(v*255))); }
  // U (x) = ao longo da cortina; V (y) = altura (0 topo, 1 base). Raios verticais, base brilhante.
  public static void Aurora(string path,int w,int h,int seed){
    var bmp=new Bitmap(w,h,PixelFormat.Format32bppArgb);
    for(int px=0;px<w;px++){
      double u=(double)px/w;
      double rays=0.18+0.82*Math.Pow(Fbm(u*48,0.5,seed,3,48),1.7)*1.6;
      rays*=0.65+0.35*Fbm(u*9,3.1,seed+7,2,9);
      double fold=0.04*Math.Sin(u*Math.PI*2*3)+0.03*Fbm(u*6,9.0,seed+3,2,6);
      for(int py=0;py<h;py++){
        double v=(double)py/h + fold;
        double rise=Sm(Math.Max(0,Math.Min(1,(v-0.02)/0.78)));
        double edge=Math.Exp(-Math.Pow((v-0.86)/0.05,2))*0.6;
        double bottom=1-Sm(Math.Max(0,Math.Min(1,(v-0.9)/0.1)));
        double streak=0.55+0.45*Fbm(u*90,v*2.5,seed+11,2,90);
        double a=(rise*rays*streak+edge*rays)*bottom;
        a=Math.Max(0,Math.Min(1,a));
        double lum=0.75+0.25*rise;
        bmp.SetPixel(px,py,Color.FromArgb(B(a),B(lum),B(lum),B(lum)));
      }
    }
    bmp.Save(path,ImageFormat.Png); bmp.Dispose();
  }
  // v44: cortina de aurora com cor embutida (mode 0 = verde->turquesa->violeta, 1 = rosa->magenta->violeta).
  // U = ao longo da cortina (repete sem emenda), V = altura (0 topo, 1 base). Base nitida e brilhante,
  // raios verticais finos de comprimentos variados que se dissolvem para cima, veu difuso por tras.
  static double Ramp(double q,double[] stops,int ch,int[,] cols){ int n=stops.Length; if(q<=stops[0]) return cols[0,ch]; for(int i=1;i<n;i++){ if(q<=stops[i]){ double t=(q-stops[i-1])/(stops[i]-stops[i-1]); t=Sm(t); return cols[i-1,ch]+(cols[i,ch]-cols[i-1,ch])*t; } } return cols[n-1,ch]; }
  public static void AuroraCurtain(string path,int w,int h,int seed,int mode,bool glowOnly){
    var bmp=new Bitmap(w,h,PixelFormat.Format32bppArgb);
    double[] st={0,0.06,0.3,0.6,1};
    int[,] c0={{215,255,235},{70,255,150},{40,215,190},{95,95,255},{185,70,235}};
    int[,] c1={{255,200,245},{250,90,215},{200,70,240},{120,70,255},{60,50,190}};
    int[,] cc=mode==0?c0:c1;
    int W1=24, W2=96, W3=220;
    for(int px=0;px<w;px++){
      double u=(double)px/w;
      double edgeV=0.88+0.035*(Fbm(u*W1/4.0,1.7,seed+5,2,W1/4)-0.5)*2;
      double r1=Math.Pow(Fbm(u*W2,0.3,seed,2,W2),2.2)*1.7;
      double r2=Math.Pow(Fbm(u*W3,4.3,seed+9,1,W3),3.0)*1.4;
      double big=0.45+0.55*Fbm(u*W1,8.2,seed+2,2,W1);
      double len=0.25+0.75*Fbm(u*W2*0.5,2.2,seed+13,2,W2/2);
      for(int py=0;py<h;py++){
        double v=(double)py/h;
        double q=Math.Max(0,(edgeV-v)/edgeV);
        double a;
        if(v>edgeV){ double d=(v-edgeV)/0.035; a=Math.Exp(-d*d)*0.9*big; q=0; }
        else{
          double veil=(0.18*Math.Exp(-q/0.35)+0.34*Math.Exp(-Math.Pow((q-0.55)/0.3,2))*Fbm(u*W1*0.5+q*1.5,5.5,seed+21,2,W1/2))*big;
          double edge=Math.Exp(-Math.Pow(q/0.035,2))*0.85*big;
          double rays=glowOnly?0:(r1*0.75+r2*0.6)*big*Math.Exp(-q/(0.16+0.5*len))*(1-Sm(Math.Min(1,q/(len*0.95+0.05))));
          a=glowOnly?(0.55*Math.Exp(-q/0.5)*big+edge*0.5):(veil+edge+rays);
        }
        a=Math.Max(0,Math.Min(1,a));
        bmp.SetPixel(px,py,Color.FromArgb(B(a),(int)Ramp(q,st,0,cc),(int)Ramp(q,st,1,cc),(int)Ramp(q,st,2,cc)));
      }
    }
    bmp.Save(path,ImageFormat.Png); bmp.Dispose();
  }
  // v44: tufo de nuvem macio (particula da bruma do mar de nuvens)
  public static void CloudPuff(string path,int n,int seed){
    var bmp=new Bitmap(n,n,PixelFormat.Format32bppArgb);
    for(int py=0;py<n;py++) for(int px=0;px<n;px++){
      double x=(px+0.5)/n*2-1, y=(py+0.5)/n*2-1; double r=Math.Sqrt(x*x+y*y*1.25);
      double f=Fbm(x*2.6+7,y*2.6+3,seed,5,0);
      double edge=1-Sm(Math.Max(0,Math.Min(1,(r-0.25)/(0.75-0.25*f))));
      double a=Math.Max(0,Math.Min(1,edge*(0.55+0.7*f)-0.08));
      double lum=0.86+0.14*(1-y)*0.5+0.06*f;
      bmp.SetPixel(px,py,Color.FromArgb(B(a),B(lum),B(lum),B(Math.Min(1,lum*1.02))));
    }
    bmp.Save(path,ImageFormat.Png); bmp.Dispose();
  }
  // Disco de nuvens em espiral (vortice), olho escuro no centro, borda difusa.
  public static void Vortex(string path,int n,int seed,double twist,double arms){
    var bmp=new Bitmap(n,n,PixelFormat.Format32bppArgb);
    for(int py=0;py<n;py++) for(int px=0;px<n;px++){
      double x=(px+0.5)/n*2-1, y=(py+0.5)/n*2-1; double r=Math.Sqrt(x*x+y*y);
      if(r>=1){ bmp.SetPixel(px,py,Color.FromArgb(0,0,0,0)); continue; }
      double ang=Math.Atan2(y,x); double sp=ang+twist*Math.Log(r+0.06);
      double ca=Math.Cos(sp), sa=Math.Sin(sp);
      double nn=Fbm(ca*2.2+4+r*3.0, sa*2.2+4+r*1.5, seed, 5, 0);
      double band=0.5+0.5*Math.Cos(sp*arms + nn*4.0);
      double dens=Math.Max(0,Math.Min(1,(nn*0.9+band*0.55-0.42)*1.9));
      double outer=1-Sm(Math.Max(0,Math.Min(1,(r-0.72)/0.28)));
      double eye=Sm(Math.Max(0,Math.Min(1,(r-0.06)/0.22)));
      double a=dens*outer*eye;
      double shade=0.55+0.45*Fbm(ca*5+r*7,sa*5,seed+5,3,0);
      double lum=shade*(0.7+0.3*r);
      bmp.SetPixel(px,py,Color.FromArgb(B(a),B(lum),B(lum),B(lum*0.98)));
    }
    bmp.Save(path,ImageFormat.Png); bmp.Dispose();
  }
  // Camada de nuvens repetivel (wrap nas bordas): algodao macio com sombreado por baixo
  public static void CloudTop(string path,int n,int seed){
    var bmp=new Bitmap(n,n,PixelFormat.Format32bppArgb);
    int W=4; double e=0.05;
    for(int py=0;py<n;py++) for(int px=0;px<n;px++){
      double u=(double)px/n*W, v=(double)py/n*W;
      double f=Fbm(u,v,seed,4,W); double b=1-Math.Abs(2*Fbm(u*2,v*2,seed+7,3,W*2)-1);
      double hgt=f*0.75+b*0.25;
      double hx=Fbm(u+e,v,seed,4,W)*0.75+(1-Math.Abs(2*Fbm((u+e)*2,v*2,seed+7,3,W*2)-1))*0.25;
      double hy=Fbm(u,v+e,seed,4,W)*0.75+(1-Math.Abs(2*Fbm(u*2,(v+e)*2,seed+7,3,W*2)-1))*0.25;
      double sl=((hgt-hx)+(hgt-hy))*5;
      double lit=Math.Max(0,Math.Min(1,0.62+sl+(hgt-0.5)*1.4)); lit=lit*lit*(3-2*lit);
      double r=196+(255-196)*lit, g=176+(246-176)*lit, bl=222+(252-222)*lit;
      bmp.SetPixel(px,py,Color.FromArgb(255,(int)r,(int)g,(int)bl));
    }
    bmp.Save(path,ImageFormat.Png); bmp.Dispose();
  }
  public static void CloudSea(string path,int n,int seed){
    var bmp=new Bitmap(n,n,PixelFormat.Format32bppArgb);
    int W=8;
    for(int py=0;py<n;py++) for(int px=0;px<n;px++){
      double u=(double)px/n*W, v=(double)py/n*W;
      double f=Fbm(u,v,seed,5,W);
      double f2=Fbm(u*0.5,v*0.5,seed+13,3,W/2);
      double d=f*0.7+f2*0.45;
      double a=Math.Max(0,Math.Min(1,(d-0.42)*3.2));
      double sh=Fbm(u+0.35,v+0.35,seed,4,W);
      double lum=0.78+0.22*Math.Max(0,Math.Min(1,(f-sh)*4+0.5));
      bmp.SetPixel(px,py,Color.FromArgb(B(a),B(lum),B(lum*0.98),B(Math.Min(1,lum*1.02))));
    }
    bmp.Save(path,ImageFormat.Png); bmp.Dispose();
  }
}
"@
[TexGen]::CloudSea((Join-Path $outDir "cloudsea.png"), 512, 23)
[TexGen]::Aurora((Join-Path $outDir "aurora_curtain.png"), 512, 256, 17)
[TexGen]::Vortex((Join-Path $outDir "vortex_a.png"), 512, 3, 3.2, 3)
[TexGen]::Vortex((Join-Path $outDir "vortex_b.png"), 512, 9, 2.4, 2)
"ok"
if ($env:TEX_AURORA2) {
  [TexGen]::AuroraCurtain((Join-Path $outDir "aurora_green.png"), 1024, 512, 41, 0, $false)
  [TexGen]::AuroraCurtain((Join-Path $outDir "aurora_magenta.png"), 1024, 512, 57, 1, $false)
  [TexGen]::AuroraCurtain((Join-Path $outDir "aurora_glow.png"), 512, 256, 63, 0, $true)
}
if ($env:TEX_PUFF) { [TexGen]::CloudPuff((Join-Path $outDir "cloud_puff.png"), 256, 77) }
if ($env:TEX_CLOUDTOP) { [TexGen]::CloudTop((Join-Path $outDir "cloud_top.png"), 512, 91) }
