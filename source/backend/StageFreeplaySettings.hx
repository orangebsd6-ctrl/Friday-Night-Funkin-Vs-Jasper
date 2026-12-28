package backend;

import objects.Character;
import flixel.input.keyboard.FlxKey;

class StageFreeplaySettings
{
 /** Persist before loading any stage assets; an unclean exit must not retry them. */
 public static function beginSession(reset:Bool = false):Bool
 {
  var recover = reset || FlxG.save.data.stageFreeplaySessionOpen == true;
  if(recover)
  {
   Mods.setDebugAllMods(false);
   var p=ClientPrefs.data;
   p.stageFreeplayStage='stage';p.stageFreeplayPlayer='bf';p.stageFreeplayOpponent='dad';p.stageFreeplaySupport='gf';
   p.stageFreeplayPlayerSkin='Default';p.stageFreeplayOpponentSkin='Default';
  }
  FlxG.save.data.stageFreeplaySessionOpen=true;
  if(recover) ClientPrefs.saveSettings();else FlxG.save.flush();
  return recover;
 }
 public static function endSession():Void
 {
  FlxG.save.data.stageFreeplaySessionOpen=false;FlxG.save.flush();
 }
 public static function animations(actor:Character):Array<String>
 {
  var result:Array<String> = [];
  if(actor != null) for(anim in actor.animationsArray)
   if(anim.anim != null && actor.hasAnimation(anim.anim) && !result.contains(anim.anim)) result.push(anim.anim);
  result.sort(Reflect.compare);return result;
 }
 public static function bindings(side:Int,actor:Character):Map<String,Int>
 {
  var data=ClientPrefs.data;if(data.stageFreeplayBindings == null) data.stageFreeplayBindings=[];
  var id=(side == 0 ? 'opponent/' : 'player/')+actor.curCharacter;
  var map=data.stageFreeplayBindings.get(id);
  if(map == null)
  {
   map=[];var defaults:Array<Int>=side == 0 ? [FlxKey.A,FlxKey.S,FlxKey.W,FlxKey.D] : [FlxKey.LEFT,FlxKey.DOWN,FlxKey.UP,FlxKey.RIGHT];
   var names=['singLEFT','singDOWN','singUP','singRIGHT'];
   for(i in 0...4) if(actor.hasAnimation(names[i])) map.set(names[i],defaults[i]);
   data.stageFreeplayBindings.set(id,map);
  }
  // Stale entries from a changed character JSON cannot invoke missing animations.
  for(name in map.keys()) if(!actor.hasAnimation(name)) map.remove(name);
  return map;
 }
 public static function keyName(code:Null<Int>):String
  return code == null || code < 0 ? 'Unbound' : InputFormatter.getKeyName(cast code);
 public static function reserved(code:Int):Bool
  return code == FlxKey.ENTER || code == FlxKey.ESCAPE || code == FlxKey.BACKSPACE || code <= 0;
 public static function catalog(category:String):Array<String>
 {
  var result:Array<String> = [];
  #if sys
  for(root in Mods.directoriesWithFile(Paths.getSharedPath(),category+'/'))
  {
   function walk(folder:String,prefix:String):Void
   {
    for(name in FileSystem.readDirectory(folder))
    {
     var path=folder+'/'+name;
     if(FileSystem.isDirectory(path)) walk(path,prefix+name+'/');
     else if(name.toLowerCase().endsWith('.json'))
     {
      var id=prefix+name.substr(0,name.length-5);
      if(!result.contains(id)) result.push(id);
     }
    }
   }
   walk(root,'');
  }
  #end
  for(id in VSliceMods.listData(category)) if(!result.contains(id)) result.push(id);
  result.sort(Reflect.compare);return result;
 }
 public static function texture(skin:String):String
  return objects.Note.defaultNoteSkin+(skin == null || skin == 'Default' ? '' : '-'+skin.toLowerCase().replace(' ','-'));
 public static function skins():Array<String>
 {
  var result=['Default'];
  for(skin in Mods.mergeAllTextsNamed('images/noteSkins/list.txt'))
  {
   skin=skin.trim();if(skin=='' || result.contains(skin)) continue;
   var key=(PlayState.isPixelStage ? 'pixelUI/' : '')+texture(skin);
   if(Paths.fileExists('images/'+key+'.png',IMAGE) && (PlayState.isPixelStage || Paths.fileExists('images/'+key+'.xml',TEXT))) result.push(skin);
  }
  return result;
 }
}
