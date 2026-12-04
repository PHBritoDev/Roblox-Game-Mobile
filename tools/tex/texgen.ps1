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
