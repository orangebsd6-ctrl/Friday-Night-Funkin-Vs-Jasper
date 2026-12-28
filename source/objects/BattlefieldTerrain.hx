package objects;

import flixel.graphics.FlxGraphic;
import openfl.display.BitmapData;
import openfl.Vector;
import haxe.io.Bytes;

private typedef TerrainVertex = { var x:Float; var y:Float; var depth:Float; var u:Float; var v:Float; }
private typedef Tile = { var pixels:haxe.ds.Vector<UInt>; var width:Int; var height:Int; }
private typedef Face = { var a:TerrainVertex; var b:TerrainVertex; var c:TerrainVertex; var tiles:Array<Tile>; var decal:Bool; }

/** The six area-one display lists in the verified US ROM use Fast3D vertices,
    triangles and tiled RGBA16 textures. Decode only this stage on demand. */
class BattlefieldTerrain extends FlxSprite
{
	public static inline final CENTER_X = 600;
	public static inline final HORIZON = 250;
	public static inline final ACTOR_DISTANCE = 1450;
	public static inline function depthScale(z:Float):Float return ACTOR_DISTANCE / (ACTOR_DISTANCE + FlxMath.bound(z,-900,10000));

	var textures:Map<String, Array<Tile>> = [];
	var faces:Array<Face> = [];
	var ground:Array<{a:TerrainVertex,b:TerrainVertex,c:TerrainVertex}> = [];
	var decal = false;
	var propX = 0.;
	var propY = 0.;
	var propZ = 0.;
	var propCos = 1.;
	var propSin = 0.;
	var buffer:FlxGraphic;
	var colors:Bytes;
	var pixelRect:lime.math.Rectangle;
	var depthBuffer:haxe.ds.Vector<Float>;
	var depthImage:BitmapData;
	var foregroundPoints = new Vector<Float>(8);
	var foregroundUV = new Vector<Float>(8);
	var previousX = Math.NaN;
	var previousY = Math.NaN;
	var cachedScale = 0.;
	var outputPoints = new Vector<Float>(8);
	var outputUV = Vector.ofArray([0.,0.,1.,0.,1.,1.,0.,1.]);
	var level:Bytes;
	var grass:Bytes;
	var tileWidth = 32;
	var tileHeight = 32;
	var textureAddress = 0;
	var intensityAlpha = false;
	var sky:FlxGraphic;
	var shadow:FlxGraphic;
	var shadowPoints=new Vector<Float>(8);
	var skyPoints = new Vector<Float>(8);
	var skyUV = new Vector<Float>(8);
	var skyIndices = Vector.ofArray([0,1,2,0,2,3]);
	var vertexBase = 0;

	public static function createTerrain():FlxSprite
	{
		#if windows
		var rom = states.editors.FridayNight64State.findBaseRom();
		if(rom != null) return new BattlefieldTerrain(sys.io.File.getBytes(rom));
		#end
		return new FlxText(50, 0, 1000, "Bob-omb Battlefield needs the US SM64 ROM in assets/64funkin/baserom.us.z64.", 28);
	}

	static inline function half(data:Bytes, p:Int):Int return data.get(p) << 8 | data.get(p+1);
	static inline function signed(data:Bytes, p:Int):Int return (half(data,p) << 16) >> 16;
	static inline function word(data:Bytes, p:Int):Int return half(data,p) << 16 | half(data,p+2);

	static function segment(rom:Bytes, base:Int):Bytes
	{
		var output = Bytes.alloc(word(rom,base+4));
		var pairs = base + word(rom,base+8);
		var literals = base + word(rom,base+12);
		var flags = base + 16;
		var pos = 0;
		while(pos < output.length)
		{
			var bits = rom.get(flags++);
			for(bit in 0...8)
			{
				if(pos == output.length) break;
				if((bits & (128 >> bit)) != 0) output.set(pos++, rom.get(literals++));
				else
				{
					var pair = half(rom,pairs);
					pairs += 2;
					var from = pos - (pair & 4095) - 1;
					for(i in 0...((pair >> 12) + 3)) output.set(pos++, output.get(from++));
				}
			}
		}
		return output;
	}

	function new(rom:Bytes)
	{
		super();
		makeGraphic(1, 1, 0xFF91CEFB);
		sky = loadSky(segment(rom,0x2ac6b0));
		level = segment(rom,0x3fc2b0);
		grass = segment(rom,0x32d070);
		for(list in [0x4390,0x9d80,0xa470,0xa920,0xdd18,0xe338])
		{
			decal = list == 0xa470;
			readList(list);
		}
		// The first two placed level objects are the gate and the tilting bridge.
		decal=false;
		for(i in 0...2)
		{
			var at=0x405a60+i*24;
			propX=signed(rom,at+4); propY=signed(rom,at+6); propZ=signed(rom,at+8);
			var yaw=signed(rom,at+12)*Math.PI/180;
			propCos=Math.cos(yaw); propSin=Math.sin(yaw);
			readList(i==0 ? 0xe458 : 0xe768);
		}
		propX=propY=propZ=propSin=0; propCos=1;
		loadCollision(segment(rom,0x201410));
		level = grass = null;
		var shade=new BitmapData(64,16,true,0);
		for(y in 0...16) for(x in 0...64)
		{
			var dx=(x-31.5)/32, dy=(y-7.5)/8;
			shade.setPixel32(x,y,Std.int(100*Math.max(0,1-dx*dx-dy*dy))<<24);
		}
		shadow=FlxGraphic.fromBitmapData(shade,true);
		shadow.incrementUseCount();

	}

	function readList(p:Int)
	{
		while(p + 8 <= level.length)
		{
			var arg = word(level,p+4);
			switch(level.get(p))
			{
				case 0xb8: return;
				case 0x06: readList(arg & 0xffffff);
				case 0xfd:
					textureAddress = arg;
					intensityAlpha = (level.get(p+1) >> 5) == 3;
				case 0xf2:
					tileWidth = ((arg >> 14) & 1023) + 1;
					tileHeight = ((arg >> 2) & 1023) + 1;
				case 0x04: vertexBase = arg & 0xffffff;
				case 0xbf:
					var verts = [for(i in 5...8) vertex(vertexBase + Std.int(level.get(p+i)/10)*16)];
					var tile = texture();
					
					addClippedFace(verts, tile);
			}
			p += 8;
		}
	}

	static function interpolate(a:TerrainVertex, b:TerrainVertex, t:Float):TerrainVertex
		return {x:a.x+(b.x-a.x)*t, y:a.y+(b.y-a.y)*t, depth:a.depth+(b.depth-a.depth)*t,
			u:a.u+(b.u-a.u)*t, v:a.v+(b.v-a.v)*t};

	function addClippedFace(input:Array<TerrainVertex>, tiles:Array<Tile>)
	{
		var polygon:Array<TerrainVertex> = [];
		var previous = input[2];
		for(v in input)
		{
			if((v.depth >= 180) != (previous.depth >= 180))
				polygon.push(interpolate(previous,v,(180-previous.depth)/(v.depth-previous.depth)));
			if(v.depth >= 180) polygon.push(v);
			previous = v;
		}
		// Lateral camera travel preserves vertex depth and the near-plane intersections.
		var projected = [for(v in polygon) {
			x:CENTER_X + v.x*0.68*ACTOR_DISTANCE/v.depth,
			y:HORIZON - v.y*0.68*ACTOR_DISTANCE/v.depth,
			depth:v.depth, u:v.u, v:v.v
		}];
		for(i in 2...projected.length)
		{
			var a=projected[0], b=projected[i-1], c=projected[i];
			faces.push({a:a,b:b,c:c,tiles:tiles,decal:decal});
		}
	}

	// Locate the walkable surface nearest the elevation of Mario's entrance.
	public function floorY(lateral:Float, distance:Float):Float
	{
		var best = Math.POSITIVE_INFINITY;
		var height = -620.;
		for(f in ground)
		{
			var a=f.a, b=f.b, c=f.c;
			var dx=b.x-a.x, dz=b.depth-a.depth, ex=c.x-a.x, ez=c.depth-a.depth;
			var area=dx*ez-ex*dz;
			if(Math.abs(area)<1) continue;
			var u=((lateral-a.x)*ez-(distance-a.depth)*ex)/area;
			var v=(dx*(distance-a.depth)-dz*(lateral-a.x))/area;
			if(u<0 || v<0 || u+v>1) continue;
			var y=a.y+u*(b.y-a.y)+v*(c.y-a.y);
			if(Math.abs(y+620)<best) { best=Math.abs(y+620); height=y; }
		}
		return HORIZON - height*0.68;
	}

	function loadCollision(common:Bytes)
	{
		// Area one's static collision stream in the checksum-verified US segment.
		var p=0xe958;
		var count=half(level,p+2);
		p+=4;
		var vertices=[];
		for(i in 0...count) { vertices.push(position(p)); p+=6; }
		while(half(level,p)!=0x41)
		{
			var surface=half(level,p);
			var triangles=half(level,p+2);
			p+=4;
			for(i in 0...triangles)
			{
				var a=vertices[half(level,p)], b=vertices[half(level,p+2)], c=vertices[half(level,p+4)];
				p+=6;
				// Winding is reversed by the map-to-camera basis. Discard walls, ceilings
				// and the death plane when looking for a place to stand.
				var up=(b.x-a.x)*(c.depth-a.depth)-(b.depth-a.depth)*(c.x-a.x);
				if(surface!=0x0a && up>1) ground.push({a:a,b:b,c:c});
			}
		}
		// All area-one special objects in the US level are bubbly trees.
		p+=4;
		var treeCount=half(level,p); p+=2;
		var pixels=new haxe.ds.Vector<UInt>(64*64);
		for(y in 0...64) for(x in 0...64)
		{
			var at=0x2de28+(x>=32 ? 0x1000 : 0)+2*(y*32+(x&31));
			pixels[y*64+x]=rgba16(half(common,at));
		}
		var tree=mipmaps(pixels,64,64);
		for(i in 0...treeCount)
		{
			var base=position(p+2); p+=8;
			var verts:Array<TerrainVertex>=[];
			for(j in 0...4)
			{
				var right=j==1 || j==2, bottom=j>=2;
				verts.push({x:base.x+(right ? 200 : -200), y:base.y+(bottom ? 0 : 600),
					depth:base.depth,u:right ? 1. : 0.,v:bottom ? 1. : 0.});
			}
			addClippedFace([verts[0],verts[1],verts[2]],tree);
			addClippedFace([verts[0],verts[2],verts[3]],tree);
		}
	}

	function vertex(at:Int):TerrainVertex
	{
		var v=position(at);
		v.u=signed(level,at+8)/(32*tileWidth); v.v=signed(level,at+10)/(32*tileHeight);
		return v;
	}

	function position(at:Int):TerrainVertex
	{
		// Look diagonally into the map from outside Mario's spawn at (-6558, 0, 6464).
		var vx=signed(level,at), vz=signed(level,at+4);
		var dx = propX+vx*propCos+vz*propSin+6558;
		var dz = propZ-vx*propSin+vz*propCos-6464;
		var depth = 380 + (dx-dz)*0.70710678;
		return {x:(dx+dz)*0.70710678, y:propY+signed(level,at+2)-620, depth:depth,
			u:0, v:0};
	}

	static inline function rgba16(c:Int):Int
	{
		var r = (c >> 11) & 31, g = (c >> 6) & 31, b = (c >> 1) & 31;
		return ((c & 1) != 0 ? 0xff000000 : 0) | (Std.int(r*255/31)<<16) | (Std.int(g*255/31)<<8) | Std.int(b*255/31);
	}

	function loadSky(data:Bytes):FlxGraphic
	{
		var skybox = new BitmapData(256,256,false,0);
		for(row in 0...8) for(col in 0...8)
		{
			// SM64 stores ten tile references per row, with two wraparound columns.
			var p = word(data,0x20000 + (row*10+col)*4) & 0xffffff;
			for(y in 0...32) for(x in 0...32)
			{
				skybox.setPixel(col*32+x,row*32+y,rgba16(half(data,p)));
				p += 2;
			}
		}
		var image = FlxGraphic.fromBitmapData(skybox,true);
		image.incrementUseCount();
		return image;
	}

	function texture():Array<Tile>
	{
		var key = textureAddress + "/" + tileWidth + "/" + tileHeight;
		if(textures.exists(key)) return textures.get(key);
		var data = (textureAddress >>> 24) == 9 ? grass : level;
		var p = textureAddress & 0xffffff;
		var pixels = new haxe.ds.Vector<UInt>(tileWidth*tileHeight);
		for(y in 0...tileHeight) for(x in 0...tileWidth)
		{
			var c = half(data,p);
			p += 2;
			var shade = c >> 8;
			pixels[y*tileWidth+x] = intensityAlpha ? ((c & 255)<<24) | (shade*0x010101) : rgba16(c);
		}
		var tiles=mipmaps(pixels,tileWidth,tileHeight);
		textures.set(key,tiles);
		return tiles;
	}

	static function mipmaps(pixels:haxe.ds.Vector<UInt>, w:Int, h:Int):Array<Tile>
	{
		var tiles:Array<Tile> = [{width:w,height:h,pixels:pixels}];
		while(w>1 && h>1)
		{
			var reduced = new haxe.ds.Vector<UInt>((w>>1)*(h>>1));
			for(y in 0...(h>>1)) for(x in 0...(w>>1))
			{
				var i=2*y*w+2*x;
				var a=pixels[i], b=pixels[i+1], c=pixels[i+w], d=pixels[i+w+1];
				var color=0;
				for(shift in [0,8,16,24])
					color |= ((((a>>>shift)&255)+((b>>>shift)&255)+((c>>>shift)&255)+((d>>>shift)&255))>>2)<<shift;
				reduced[y*(w>>1)+x]=color;
			}
			w >>= 1; h >>= 1; pixels=reduced;
			tiles.push({width:w,height:h,pixels:pixels});
		}
		return tiles;
	}

	function rasterize(f:Face, left:Float, top:Float, pixelScale:Float, w:Int, h:Int)
	{
		
		var a=f.a, b=f.b, c=f.c;
		var za=1/a.depth, zb=1/b.depth, zc=1/c.depth;
		var cameraX=previousX*ACTOR_DISTANCE, cameraY=previousY*ACTOR_DISTANCE;
		var ax=(a.x-cameraX*za-left)*pixelScale, bx=(b.x-cameraX*zb-left)*pixelScale, cx=(c.x-cameraX*zc-left)*pixelScale;
		var ay=(a.y-cameraY*za-top)*pixelScale, by=(b.y-cameraY*zb-top)*pixelScale, cy=(c.y-cameraY*zc-top)*pixelScale;
		var area=(bx-ax)*(cy-ay)-(cx-ax)*(by-ay);
		if(Math.abs(area)<0.01) return;
		var x0=Std.int(Math.max(0,Math.floor(Math.min(ax,Math.min(bx,cx)))));
		var x1=Std.int(Math.min(w,Math.ceil(Math.max(ax,Math.max(bx,cx)))));
		var y0=Std.int(Math.max(0,Math.floor(Math.min(ay,Math.min(by,cy)))));
		var y1=Std.int(Math.min(h,Math.ceil(Math.max(ay,Math.max(by,cy)))));
		if(x0>=x1 || y0>=y1) return;
		var tile=f.tiles[0];
		var footprint=Math.abs(((b.u-a.u)*(c.v-a.v)-(c.u-a.u)*(b.v-a.v))*tile.width*tile.height/area);
		var mip=0;
		while(footprint>4 && mip+1<f.tiles.length) { mip++; footprint*=0.25; }
		tile=f.tiles[mip];
		var du=(cy-ay)/area, dv=(ay-by)/area;
		var dw=-du-dv;
		var au=a.u*za, av=a.v*za, bu=b.u*zb-au, bv=b.v*zb-av, cu=c.u*zc-au, cv=c.v*zc-av;
		var tw=tile.width, th=tile.height, pixels=tile.pixels;
		var bias=f.decal ? 1.00015 : 1.;
		for(y in y0...y1)
		{
			var u=((x0+0.5-ax)*(cy-ay)-(y+0.5-ay)*(cx-ax))/area;
			var v=((bx-ax)*(y+0.5-ay)-(by-ay)*(x0+0.5-ax))/area;
			// Clip the scanline to the three triangle edges before sampling pixels.
			var start=0., end=1.*(x1-x0);
			var edge=u+0.000001;
			if(du>0) start=Math.max(start,-edge/du);
			else if(du<0) end=Math.min(end,-edge/du);
			else if(edge<0) continue;
			edge=v+0.000001;
			if(dv>0) start=Math.max(start,-edge/dv);
			else if(dv<0) end=Math.min(end,-edge/dv);
			else if(edge<0) continue;
			edge=1.000001-u-v;
			if(dw>0) start=Math.max(start,-edge/dw);
			else if(dw<0) end=Math.min(end,-edge/dw);
			else if(edge<0) continue;
			var first=Std.int(Math.ceil(start)), last=Std.int(Math.min(x1-x0,Math.floor(end)+1));
			if(first>=last) continue;
			u+=du*first; v+=dv*first;
			var z=za+u*(zb-za)+v*(zc-za);
			var uz=au+u*bu+v*cu, vz=av+u*bv+v*cv;
			var dz=du*(zb-za)+dv*(zc-za), ds=du*bu+dv*cu, dt=du*bv+dv*cv;
			var index=y*w+x0+first;
			for(x in first...last)
			{
				var test=z*bias;
				if(test>depthBuffer[index])
				{
					var inverse=1/z;
					var tx=Math.floor(uz*tw*inverse)&(tw-1);
					var ty=Math.floor(vz*th*inverse)&(th-1);
					var color=pixels[ty*tw+tx];
					if(color>>>24>=128) { colors.setInt32(index<<2,color|0xff000000); depthBuffer[index]=test; }
				}
				index++; z+=dz; uz+=ds; vz+=dt;
			}
		}
	}

	public function drawForeground(cam:FlxCamera, bounds:flixel.math.FlxRect, ratio:Float, mask:BattlefieldMask)
	{
		if(buffer==null || !cam.visible) return;
		var l=outputPoints[0], t=outputPoints[1], r=outputPoints[2], b=outputPoints[5];
		var x0=Math.max(l,bounds.x-cam.scroll.x*ratio), y0=Math.max(t,bounds.y-cam.scroll.y*ratio);
		var x1=Math.min(r,bounds.right-cam.scroll.x*ratio), y1=Math.min(b,bounds.bottom-cam.scroll.y*ratio);
		if(x1<=x0 || y1<=y0) return;
		for(i in 0...4)
		{
			var x=(i==0 || i==3) ? x0 : x1;
			var y=i<2 ? y0 : y1;
			foregroundPoints[i*2]=x; foregroundPoints[i*2+1]=y;
			foregroundUV[i*2]=(x-l)/(r-l); foregroundUV[i*2+1]=(y-t)/(b-t);
		}
		mask.mapDepth.input=depthImage;
		mask.actorDistance.value[0]=ACTOR_DISTANCE/ratio-3;
		cam.drawTriangles(buffer,foregroundPoints,skyIndices,foregroundUV,null,null,null,false,false,null,mask);
	}

	public function drawContactShadow(cam:FlxCamera, anchor:Float, floor:Float, ratio:Float, radius:Float)
	{
		var cx=CENTER_X+(anchor-CENTER_X)*ratio-cam.scroll.x*ratio;
		var cy=HORIZON+(floor-HORIZON)*ratio-cam.scroll.y*ratio;
		var rx=radius*ratio, ry=rx*0.17;
		shadowPoints[0]=shadowPoints[6]=cx-rx; shadowPoints[2]=shadowPoints[4]=cx+rx;
		shadowPoints[1]=shadowPoints[3]=cy-ry; shadowPoints[5]=shadowPoints[7]=cy+ry;
		cam.drawTriangles(shadow,shadowPoints,skyIndices,outputUV,null,null,null,false,true);
	}

	override public function draw()
	{
		for(cam in cameras)
		{
			if(!cam.visible || !cam.exists) continue;
			var left = cam.viewMarginLeft - 1, top = cam.viewMarginTop - 1;
			var right = left + cam.viewWidth + 2, bottom = top + cam.viewHeight + 2;
			for(i in 0...4)
			{
				var sx = (i == 0 || i == 3) ? left : right;
				var sy = i < 2 ? top : bottom;
				skyPoints[i*2] = sx; skyPoints[i*2+1] = sy;
				skyUV[i*2] = 0.3 + (sx + cam.scroll.x*0.1)/4800;
				skyUV[i*2+1] = Math.max(0.002,Math.min(0.998,0.35+(sy+cam.scroll.y*0.1)/1800));
			}
			cam.drawTriangles(sky,skyPoints,skyIndices,skyUV);
			var offsetX = cam.scroll.x - x;
			var offsetY = cam.scroll.y - y;
			// Bound software fill cost independently of desktop resolution. Flixel
			// applies beat zoom to this surface, just as it does to the actors.
			var spanX=Math.max(cam.width*1.1,cam.viewWidth+4);
			var spanY=Math.max(cam.height*1.1,cam.viewHeight+4);
			// Higher requested frame rates trade terrain resolution for fill time.
			var renderWidth=backend.PerformanceSettings.terrainWidth(FlxG.drawFramerate);
			var pixelScale=Math.min(0.6,Math.min(renderWidth/spanX,renderWidth*0.5625/spanY));
			var w=Std.int(Math.ceil(spanX*pixelScale)), h=Std.int(Math.ceil(spanY*pixelScale));
			var l=(cam.width-spanX)*0.5, t=(cam.height-spanY)*0.5;
			if(buffer==null || buffer.width!=w || buffer.height!=h)
			{
				if(buffer!=null) buffer.decrementUseCount();
				buffer=FlxGraphic.fromBitmapData(new BitmapData(w,h,true,0),true);
				buffer.incrementUseCount();
				if(depthImage!=null) depthImage.dispose();
				depthImage=new BitmapData(w,h,false,0);
				colors=Bytes.alloc(w*h*4); depthBuffer=new haxe.ds.Vector<Float>(w*h);
				pixelRect=new lime.math.Rectangle(0,0,w,h);
				previousX=Math.NaN;
			}
			if(previousX!=offsetX || previousY!=offsetY || cachedScale!=pixelScale)
			{
				colors.fill(0,colors.length,0);
				for(i in 0...depthBuffer.length) depthBuffer[i]=0;
				previousX=offsetX;
				previousY=offsetY;
				cachedScale = pixelScale;
				for(f in faces) rasterize(f,l,t,pixelScale,w,h);
				buffer.bitmap.image.setPixels(pixelRect,colors,BGRA32);
				for(i in 0...depthBuffer.length)
				{
					var distance=depthBuffer[i]>0 ? Std.int(Math.min(65535,1/depthBuffer[i])) : 65535;
					colors.setInt32(i<<2,0xff000000 | distance);
				}
				depthImage.image.setPixels(pixelRect,colors,BGRA32);
				
			}
			
			outputPoints[0]=outputPoints[6]=l; outputPoints[2]=outputPoints[4]=l+w/pixelScale;
			outputPoints[1]=outputPoints[3]=t; outputPoints[5]=outputPoints[7]=t+h/pixelScale;
			cam.drawTriangles(buffer,outputPoints,skyIndices,outputUV,null,null,null,false,true);

		}
	}

	override public function destroy()
	{
		faces = []; ground = [];
		colors=null; depthBuffer=null;
		if(depthImage!=null) depthImage.dispose();
		if(buffer!=null) buffer.decrementUseCount();
		sky.decrementUseCount();
		shadow.decrementUseCount();
		
		textures.clear();
		super.destroy();
	}
}

class BattlefieldMask extends flixel.system.FlxAssets.FlxShader
{
	@:glFragmentSource('
		#pragma header
		uniform sampler2D mapDepth;
		uniform float actorDistance;
		void main() {
			vec4 depth = texture2D(mapDepth, openfl_TextureCoordv);
			float distance = dot(floor(depth.gb * 255.0 + 0.5), vec2(256.0, 1.0));
			if (distance >= actorDistance) discard;
			gl_FragColor = flixel_texture2D(bitmap, openfl_TextureCoordv);
		}
	')
	public function new()
	{
		super();
		mapDepth.filter = NEAREST;
		actorDistance.value = [0.];
	}
}
