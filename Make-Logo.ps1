# Cuts the ray out of the club's full logo (assets\source\club-logo-full.png) into assets\logo-ray.png.
# Run: powershell -ExecutionPolicy Bypass -File .\Make-Logo.ps1
param([string]$Src = (Join-Path $PSScriptRoot 'assets\source\club-logo-full.png'), [string]$Dst = (Join-Path $PSScriptRoot 'assets\logo-ray.png'), [int]$Pad = 4)
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System; using System.Collections.Generic; using System.Drawing;
public static class Ray {
  // Keeps the largest shape whose box sits in the top-right (the ray) plus any small shapes
  // lying entirely in the ray's area to the right of the wording; everything else becomes transparent.
  public static string Crop(string src, string dst, int pad) {
    var bmp = new Bitmap(src); int w=bmp.Width, h=bmp.Height;
    var px = new Color[w*h];
    for (int y=0;y<h;y++) for (int x=0;x<w;x++) px[y*w+x]=bmp.GetPixel(x,y);
    var lab = new int[w*h]; var boxes = new List<int[]>(); int n=0; var st=new Stack<int>();
    for (int i=0;i<w*h;i++){ if(px[i].A==0||lab[i]!=0) continue; n++; int x0=w,y0=h,x1=0,y1=0,c=0; st.Push(i); lab[i]=n;
      while(st.Count>0){int p=st.Pop();int X=p%w,Y=p/w;c++; if(X<x0)x0=X; if(X>x1)x1=X; if(Y<y0)y0=Y; if(Y>y1)y1=Y;
        for(int dy=-1;dy<=1;dy++)for(int dx=-1;dx<=1;dx++){int nx=X+dx,ny=Y+dy; if(nx<0||ny<0||nx>=w||ny>=h)continue;int q=ny*w+nx; if(px[q].A>0&&lab[q]==0){lab[q]=n;st.Push(q);}}}
      boxes.Add(new int[]{n,c,x0,y0,x1,y1}); }
    int[] ray=null; foreach(var b in boxes) if(b[2]>w/2 && b[3]<10 && (ray==null||b[1]>ray[1])) ray=b;
    var keep = new HashSet<int>(); keep.Add(ray[0]);
    foreach(var b in boxes) if(b[0]!=ray[0] && b[2]>=485 && b[5]<=ray[5]+2 && b[1]<400) keep.Add(b[0]);
    int minx=w,miny=h,maxx=0,maxy=0;
    for(int i=0;i<w*h;i++) if(px[i].A>0 && keep.Contains(lab[i])){int X=i%w,Y=i/w; if(X<minx)minx=X; if(X>maxx)maxx=X; if(Y<miny)miny=Y; if(Y>maxy)maxy=Y;}
    int ow=maxx-minx+1+2*pad, oh=maxy-miny+1+2*pad;
    var outb=new Bitmap(ow,oh,System.Drawing.Imaging.PixelFormat.Format32bppArgb);
    for(int y=miny;y<=maxy;y++) for(int x=minx;x<=maxx;x++){int i=y*w+x; if(px[i].A>0&&keep.Contains(lab[i])) outb.SetPixel(x-minx+pad,y-miny+pad,px[i]);}
    outb.Save(dst, System.Drawing.Imaging.ImageFormat.Png);
    return "kept shapes: "+keep.Count+", output "+ow+"x"+oh;
  }
}
"@
[Ray]::Crop($Src, $Dst, $Pad)
