package backend;

import haxe.io.Bytes;
import haxe.io.BytesBuffer;
import haxe.io.Input;

/** Read only player1 at the chart root or song wrapper. Note arrays stay unallocated. */
class ChartPlayerHeader
{
 #if sys
 public static function read(path:String):String
 {
  var input=sys.io.File.read(path);var result:String;
  try {result=readInput(input);}catch(e:Dynamic){input.close();throw e;}
  input.close();return result;
 }
 #end
 public static function readInput(input:Input):String
 {
  var buffer=Bytes.alloc(32768);var depth=0;var songDepth=-1;
  var objects:Array<Bool>=[];var expectingKeys:Array<Bool>=[];var keys:Array<String>=[];
  var quoted=false;var escaped=false;var token:BytesBuffer=null;var tokenKind=0;var tokenSize=0;
  var wrapped=false;var songName=false;var rootPlayer:String=null;
  try
  {
   while(true)
   {
    var count=input.readBytes(buffer,0,buffer.length);if(count==0)break;
    for(i in 0...count)
    {
     var c=buffer.get(i);
     if(quoted)
     {
      if(c==34&&!escaped)
      {
       quoted=false;
       if(token!=null)
       {
        var value:String=haxe.Json.parse('"'+token.getBytes().toString()+'"');
        switch(tokenKind)
        {
         case 1:keys[depth]=value;
         case 2:
          if(depth==songDepth)return value;
          rootPlayer=value;if(songName&&!wrapped)return rootPlayer;
         case 3:songName=true;if(rootPlayer!=null&&!wrapped)return rootPlayer;
        }
       }
       token=null;tokenKind=0;
      }
      else
      {
       if(token!=null){if(++tokenSize>4096)token=null;else token.addByte(c);}
       escaped=c==92&&!escaped;
      }
      continue;
     }
     switch(c)
     {
      case 34:
       quoted=true;escaped=false;tokenSize=0;tokenKind=0;
       if(depth>0&&objects[depth]&&(depth==1||depth==songDepth))
       {
        if(expectingKeys[depth])tokenKind=1;
        else if(keys[depth]=='player1')tokenKind=2;
        else if(depth==1&&keys[depth]=='song')tokenKind=3;
       }
       token=tokenKind==0?null:new BytesBuffer();
      case 123,91:
       var song=c==123&&depth==1&&objects[depth]&&keys[depth]=='song';
       depth++;objects[depth]=c==123;expectingKeys[depth]=c==123;keys[depth]=null;
       if(song){songDepth=depth;wrapped=true;}
      case 58:if(depth>0)expectingKeys[depth]=false;
      case 44:if(depth>0){expectingKeys[depth]=objects[depth];keys[depth]=null;}
      case 125,93:
       if(depth==songDepth)return null;
       depth--;if(depth<0)return null;
     }
    }
   }
  }
  catch(_:haxe.io.Eof) {}
  return quoted||depth!=0?null:wrapped?null:rootPlayer;
 }
}
