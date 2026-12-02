param([string]$name, [string]$stops, [int]$stars = 0, [int]$size = 1024, [string]$outDir)
# stops: "elev:r,g,b;elev:r,g,b;..." (elevacao em graus, crescente)
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Drawing;
using System.Drawing.Imaging;
public static class SkyGen {
  static double[] E; static double[][] C;
  public static void Parse(string s){
    var parts = s.Split(';'); E = new double[parts.Length]; C = new double[parts.Length][];
    for (int i=0;i<parts.Length;i++){ var kv=parts[i].Split(':'); E[i]=double.Parse(kv[0], System.Globalization.CultureInfo.InvariantCulture); var c=kv[1].Split(','); C[i]=new double[]{double.Parse(c[0]),double.Parse(c[1]),double.Parse(c[2])}; }
  }
  static double[] Grad(double e){
    if (e<=E[0]) return C[0]; if (e>=E[E.Length-1]) return C[C.Length-1];
    for (int i=0;i<E.Length-1;i++){ if (e>=E[i] && e<=E[i+1]){ double t=(e-E[i])/(E[i+1]-E[i]); t=t*t*(3-2*t); return new double[]{C[i][0]+(C[i+1][0]-C[i][0])*t, C[i][1]+(C[i+1][1]-C[i][1])*t, C[i][2]+(C[i+1][2]-C[i][2])*t}; } }
    return C[0];
  }
  static uint H(int x,int y,int z){ unchecked { uint h=(uint)(x*374761393 + y*668265263 + z*2147483647); h=(h^(h>>13))*1274126177; return h^(h>>16);} }
  public static void Face(string path, int size, int face, int stars){
    var bmp = new Bitmap(size,size,PixelFormat.Format24bppRgb);
    var rnd = new Random(face*7919+17);
    for (int py=0;py<size;py++) for (int px=0;px<size;px++){
      double u=(px+0.5)/size*2-1, v=(py+0.5)/size*2-1; double x,y,z;
      switch(face){ case 0: x=1;y=-v;z=-u;break; case 1: x=-1;y=-v;z=u;break; case 2: x=u;y=1;z=v;break; case 3: x=u;y=-1;z=-v;break; case 4: x=u;y=-v;z=1;break; default: x=-u;y=-v;z=-1;break; }
      double len=Math.Sqrt(x*x+y*y+z*z); double e=Math.Asin(y/len)*180/Math.PI;
      var c=Grad(e);
      double d=((H(px,py,face)&255)/255.0-0.5)*2.2; // dither anti-banding
      int r=(int)Math.Max(0,Math.Min(255,c[0]+d)), g=(int)Math.Max(0,Math.Min(255,c[1]+d)), b=(int)Math.Max(0,Math.Min(255,c[2]+d));
      bmp.SetPixel(px,py,Color.FromArgb(r,g,b));
    }
    if (stars>0){
      for (int i=0;i<stars;i++){ int sx=rnd.Next(size), sy=rnd.Next(size);
        double u=(sx+0.5)/size*2-1, v=(sy+0.5)/size*2-1; double yy = face==2?1:(face==3?-1:-v);
        double e=Math.Asin(yy/Math.Sqrt(u*u+v*v+1))*180/Math.PI; if (e<6) continue;
        double br=rnd.NextDouble(); br=br*br; int a=(int)(120+135*br);
        var bc=bmp.GetPixel(sx,sy); bmp.SetPixel(sx,sy,Color.FromArgb(Math.Min(255,bc.R+a),Math.Min(255,bc.G+a),Math.Min(255,bc.B+a)));
        if (br>0.6 && sx+1<size){ var b2=bmp.GetPixel(sx+1,sy); bmp.SetPixel(sx+1,sy,Color.FromArgb(Math.Min(255,b2.R+a/2),Math.Min(255,b2.G+a/2),Math.Min(255,b2.B+a/2))); }
      }
    }
    bmp.Save(path, ImageFormat.Png); bmp.Dispose();
  }
}
"@
[SkyGen]::Parse($stops)
$names = @("Rt","Lf","Up","Dn","Bk","Ft")
for ($f = 0; $f -lt 6; $f++) { [SkyGen]::Face((Join-Path $outDir ("{0}_{1}.png" -f $name, $names[$f])), $size, $f, $stars) }
"ok"
