package backend;

/** One input edge per physical press. No broadcasts, clones, or hidden character listeners. */
class StageFreeplayInput
{
 var down:Map<Int, Bool> = [];
 var pending:Array<Int> = [];
 public function press(key:Int):Void
 {
  if(!down.exists(key)){down.set(key,true);pending.push(key);}
 }
 public function release(key:Int):Void {down.remove(key);}
 public function drain():Array<Int> {var result=pending;pending=[];return result;}
 public function new() {}
 public function prime(pressed:Array<Int>):Void
 {
  pending=[];down.clear();for(key in pressed) down.set(key,true);
 }
 public static function route(keys:Array<Int>,maps:Array<Map<String,Int>>):Array<{side:Int,animation:String,key:Int}>
 {
  var result:Array<{side:Int,animation:String,key:Int}>=[];
  for(key in keys)
  {
   var found=false;
   for(side in 0...maps.length)
   {
    var names=[for(name in maps[side].keys())name];names.sort(Reflect.compare);
    for(name in names)if(maps[side].get(name)==key)
    {result.push({side:side,animation:name,key:key});found=true;break;}
    if(found)break;
   }
  }
  return result;
 }
 public function edges(pressed:Array<Int>):Array<Int>
 {
  var result:Array<Int> = [];
  for(key in pressed) if(!down.exists(key)) result.push(key);
  prime(pressed);return result;
 }
}
