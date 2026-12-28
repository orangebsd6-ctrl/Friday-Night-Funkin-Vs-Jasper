package backend;

import backend.PlayerRoster.PlayerEntry;
import flixel.util.FlxSave;

/** Per-difficulty BF-slot matching, backed by a small, separately saved header cache. */
class FreeplayPlayerFilter
{
 public var player(default,null):PlayerEntry;
 public var enabled(default,null):Bool;
 var definitions:Map<String,String>=[];
 var playerDefinition:String;
 static var headers:Map<String,Dynamic>;
 static var save:FlxSave;
 static var dirty=false;
 static var diskReads=0;
 public function new()
 {
  enabled=ClientPrefs.data.characterSelect;
  player=enabled?PlayerRoster.selectedPlayable():null;
  playerDefinition=player==null?null:canonical(player.file);
 }
 public function matches(path:String,folder:String,?declaredPlayer:String):Bool
 {
  if(!enabled)return true;
  if(player==null)return false;
  var id=declaredPlayer;
  if(id==null)id=header(path);
  if(id==null||normalizeId(id)!=normalizeId(player.character))return false;
  var key=folder+'/'+id;
  if(!definitions.exists(key))
  {
   definitions.set(key,canonical(chartDefinition(folder,id)));
  }
  // Equal IDs in two mods can still describe different characters.
  return playerDefinition!=null&&definitions.get(key)==playerDefinition;
 }
 /** Global asset replacements do not change the authored owner of a base character. */
 static function chartDefinition(folder:String,id:String):String
 {
  var file=definitionIn(folder,id);
  if(file==null&&folder!=null&&folder!='')file=definitionIn('',id);
  if(file!=null)return file;
  // A globally shared custom character with no base definition can still be referenced.
  return PlayerRoster.inMod(folder,function()
  {
   var path=VSliceMods.characterFile(id);
   return path!=null?path:Paths.getPath('characters/'+id+'.json',TEXT);
  });
 }
 static function definitionIn(folder:String,id:String):String
 {
  for(key in ['data/characters/'+id+'.json','gameplay/characters/'+id+'/'+id.split('/').pop()+'.json','characters/'+id+'.json'])
  {
   var file=folder==null||folder==''?Paths.getSharedPath(key):VSliceMods.resolve(folder,key);
   if(file!=null&&FileSystem.exists(file)&&!FileSystem.isDirectory(file))return file;
  }
  return null;
 }
 static function normalizeId(id:String):String
 {
  var result=id.trim().replace('\\','/');
  return #if windows result.toLowerCase() #else result #end;
 }
 static function canonical(path:String):String
 {
  if(path==null)return null;
  #if sys
  try {path=FileSystem.fullPath(path);}catch(e:Dynamic){return null;}
  #end
  path=path.replace('\\','/');return #if windows path.toLowerCase() #else path #end;
 }
 static function initialize():Void
 {
  if(headers!=null)return;
  headers=[];save=new FlxSave();
  if(!save.bind('chart_player_cache_v1',CoolUtil.getSavePath())){save=null;return;}
  if(save.data.version==1&&Std.isOfType(save.data.headers,haxe.ds.StringMap))headers=cast save.data.headers;
 }
 static function header(path:String):String
 {
  #if sys
  initialize();
  try
  {
   var stat=FileSystem.stat(path);var key=canonical(path);var entry=headers.get(key);
   if(entry!=null&&entry.size==stat.size&&entry.modified==stat.mtime.getTime())
   {entry.used=Date.now().getTime();return entry.player;}
   diskReads++;var id=ChartPlayerHeader.read(path);
   headers.set(key,{size:stat.size,modified:stat.mtime.getTime(),player:id,used:Date.now().getTime()});dirty=true;return id;
  }
  catch(e:Dynamic){trace('Could not read chart player: '+path+': '+e);}
  #end
  return null;
 }
 public static function flush():Void
 {
  if(!dirty||headers==null||save==null)return;
  var keys=[for(key in headers.keys())key];
  if(keys.length>8192)
  {
   keys.sort(function(a,b)return Reflect.compare(headers.get(a).used,headers.get(b).used));
   for(i in 0...keys.length-8192)headers.remove(keys[i]);
  }
  save.data.version=1;save.data.headers=headers;save.flush();dirty=false;
 }
}
