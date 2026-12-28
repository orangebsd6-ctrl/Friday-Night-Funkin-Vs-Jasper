package cutscenes;

import haxe.Json;
import flixel.math.FlxRect;
import flixel.util.FlxSpriteUtil;
import objects.Character;
import openfl.utils.Assets;

typedef DialogueFile = {var dialogue:Array<DialogueLine>;}
typedef DialogueLine = {
 var text:Null<String>;
 @:optional var speaker:Null<String>;
 @:optional var name:Null<String>;
 @:optional var portrait:Null<String>;
 @:optional var expression:Null<String>;
 @:optional var boxState:Null<String>;
 @:optional var speed:Null<Float>;
 @:optional var sound:Null<String>;
}

/** Four reusable text textures, clipped to reveal text without rebuilding glyphs. */
class DialogueBoxPsych extends FlxSpriteGroup
{
 public static inline var DEFAULT_TEXT_X=175;
 public static inline var DEFAULT_TEXT_Y=460;
 public static inline var LONG_TEXT_ADD=24;
 public static inline var LEFT_CHAR_X=-60;
 public static inline var RIGHT_CHAR_X=-100;
 public static inline var DEFAULT_CHAR_Y=60;
 static inline var ROWS=4;
 static inline var WIDTH=560;
 static inline var ROW_HEIGHT=30;
 public var finishThing:Void->Void;
 public var nextDialogueThing:Void->Void;
 public var skipDialogueThing:Void->Void;
 public var anchorProvider:String->FlxPoint->Void;
 public var acceptInput=true;
 public var finished(default,null)=false;
 public var typing(default,null)=false;
 public var currentText(default,null)=-1;
 public var page(default,null)=0;
 public var pageCount(get,never):Int;
 public var closeSound='dialogueClose';
 public var closeVolume:Float=1;
 var lines:Array<DialogueLine>;
 var chunks:Array<String>=[];
 var rows:Array<FlxText>=[];
 var clips:Array<FlxRect>=[];
 var lengths:Array<Int>=[];
 var probe:FlxText;
 var body:FlxSprite;
 var tail:FlxSprite;
 var title:FlxText;
 var hint:FlxText;
 var counter:FlxText;
 var anchor=FlxPoint.get();
 var point=FlxPoint.get();
 var bodyHeight=0;
 var angry=false;
 var shown=0;
 var total=0;
 var timer=0.;
 var interval=0.035;
 var soundClock=0.;
 var soundKey:String;
 var voice:FlxSound;
 var music:FlxSound;
 var started=false;
 var disposed=false;
 var stage:PlayState;
 var actor:Character;
 var actorSkip=false;
 var actorSpecial=false;
 var controlled=false;

 public function new(file:DialogueFile,?song:String=null)
 {
  super(); lines=normalize(file).dialogue;
  if(Std.isOfType(FlxG.state,PlayState))stage=cast FlxG.state;
  body=new FlxSprite().makeGraphic(WIDTH,220,FlxColor.TRANSPARENT,true);add(body);
  tail=new FlxSprite().makeGraphic(26,24,FlxColor.TRANSPARENT,true);
  FlxSpriteUtil.drawPolygon(tail,[FlxPoint.weak(1,0),FlxPoint.weak(25,0),FlxPoint.weak(13,23)],FlxColor.WHITE,{thickness:3,color:0xFF242232});add(tail);
  title=field(18,WIDTH-120);add(title);counter=field(14,94);counter.alignment=RIGHT;add(counter);
  for(i in 0...ROWS){var row=field(22,WIDTH-48);row.textField.wordWrap=false;rows.push(row);clips.push(new FlxRect());add(row);}
  probe=field(22,WIDTH-48);
  hint=field(16,FlxG.initialWidth-48);hint.setFormat(Paths.font('hslice-vcr.ttf'),16,FlxColor.WHITE,CENTER,OUTLINE,FlxColor.BLACK);
  hint.text='ACCEPT: reveal / next    BACK: skip conversation';add(hint);scrollFactor.set();visible=false;
  if(song!=null&&song.trim()!=''&&Paths.fileExists('music/'+song+'.ogg',SOUND))
  {music=new FlxSound().loadEmbedded(Paths.music(song),true);music.volume=.65;FlxG.sound.list.add(music);music.play();}
 }
 static function field(size:Int,width:Float):FlxText
 {var t=new FlxText(0,0,width,'',size);t.setFormat(Paths.font('hslice-vcr.ttf'),size,0xFF242232);t.scrollFactor.set();return t;}
 public static function normalize(value:Dynamic):DialogueFile
 {
  var result:Array<DialogueLine>=[];
  if(value==null||!Std.isOfType(value.dialogue,Array))return {dialogue:result};
  for(raw in (cast value.dialogue:Array<Dynamic>))
  {
   if(raw==null||!Std.isOfType(raw.text,String))continue;
   function str(key:String,fallback:String):String {var v=Reflect.field(raw,key);return Std.isOfType(v,String)?v:fallback;}
   var speed:Float=Std.isOfType(raw.speed,Float)||Std.isOfType(raw.speed,Int)?raw.speed:.035;
   result.push({text:Std.string(raw.text).substr(0,20000),speaker:str('speaker',str('portrait','bf')),name:str('name',''),portrait:str('portrait',''),
    expression:str('expression',''),boxState:str('boxState','normal'),speed:Math.isFinite(speed)?FlxMath.bound(speed,0,.5):.035,sound:str('sound','dialogue')});
  }
  return {dialogue:result};
 }
 public static function parseText(value:String):DialogueFile
 {
  if(value==null)return {dialogue:[]};
  if(value.charCodeAt(0)==0xFEFF)value=value.substr(1);
  return normalize(Json.parse(value));
 }
 public static function parseDialogue(path:String):DialogueFile
 {
  try {
   #if sys
   if(FileSystem.exists(path))return parseText(File.getContent(path));
   #end
   if(Assets.exists(path,TEXT))return parseText(Assets.getText(path));
  }catch(error:Dynamic){trace('Could not read dialogue '+path+': '+error);}
  return {dialogue:[]};
 }
 public static function dummy():DialogueFile return {dialogue:[{speaker:'bf',text:'Dialogue not found.'}]};
 // Legacy portrait editor compatibility. Runtime does not use portrait art.
 public static function updateBoxOffsets(box:FlxSprite):Void {box.centerOffsets();box.updateHitbox();}
 inline function get_pageCount():Int return Std.int(Math.max(1,Math.ceil(chunks.length/ROWS)));
 public function previewLine(line:DialogueLine):Void
 {lines=normalize({dialogue:[line]}).dialogue;finished=false;started=true;currentText=0;if(lines.length>0)showLine();}
 function showLine():Void
 {
  restoreActor();var line=lines[currentText];page=0;
  title.text=line.name!=''?line.name:displayName(line.speaker);interval=line.speed;angry=line.boxState=='angry';
  probe.text=line.text.replace('\r','');chunks=[];
  for(i in 0...probe.textField.numLines)chunks.push(probe.textField.getLineText(i).replace('\n','').replace('\r',''));
  if(chunks.length==0)chunks.push('');setVoice(line.sound);actor=resolveActor(line.speaker);
  if(actor!=null&&line.expression!=''&&actor.hasAnimation(line.expression))
  {actorSkip=actor.skipDance;actorSpecial=actor.specialAnim;controlled=true;actor.playAnim(line.expression,true);actor.skipDance=true;actor.specialAnim=true;}
  showPage();if(currentText>0&&nextDialogueThing!=null)nextDialogueThing();
 }
 function showPage():Void
 {
  var count=Std.int(Math.min(ROWS,chunks.length-page*ROWS));var height=58+count*ROW_HEIGHT;
  var color:FlxColor=angry?0xFFFFE8EC:FlxColor.WHITE;
  if(bodyHeight!=height||body.color!=color)
  {bodyHeight=height;body.pixels.fillRect(body.pixels.rect,FlxColor.TRANSPARENT);FlxSpriteUtil.drawRoundRect(body,2,2,WIDTH-4,height-4,28,28,FlxColor.WHITE,{thickness:4,color:angry?0xFFB53C56:0xFF242232});body.color=color;}
  lengths=[];total=0;shown=0;timer=0;typing=true;
  for(i in 0...ROWS){rows[i].visible=i<count;rows[i].text=i<count?chunks[page*ROWS+i]:'';lengths.push(rows[i].text.length);total+=lengths[i];}
  counter.text=(currentText+1)+'/'+lines.length+(pageCount>1?'  '+(page+1)+'/'+pageCount:'');visible=true;
  if(interval<=0||total==0)reveal();else updateClips();positionBubble();
 }
 function setVoice(key:String):Void
 {
  if(key==null||key=='')key='dialogue';if(soundKey==key)return;soundKey=key;
  if(voice!=null){FlxG.sound.list.remove(voice);voice.destroy();voice=null;}
  if(key!='none'&&Paths.fileExists('sounds/'+key+'.ogg',SOUND)){voice=new FlxSound().loadEmbedded(Paths.sound(key));voice.volume=.3;FlxG.sound.list.add(voice);}
 }
 function updateClips():Void
 {
  var remaining=shown;
  for(i in 0...ROWS)
  {
   var count=Std.int(Math.min(lengths[i],Math.max(0,remaining)));remaining-=lengths[i];
   var edge=count>0?rows[i].textField.getCharBoundaries(count-1):null;
   var width=count==lengths[i]&&count>0?rows[i].width:edge!=null?edge.right+2:0;
   clips[i].set(0,0,width,ROW_HEIGHT+8);rows[i].clipRect=clips[i];
  }
 }
 public function reveal():Void {shown=total;typing=false;updateClips();if(voice!=null)voice.stop();}
 public function advance():Void
 {
  if(finished||!started)return;
  if(typing){reveal();if(skipDialogueThing!=null)skipDialogueThing();return;}
  if(page+1<pageCount){page++;showPage();return;}
  currentText++;if(currentText>=lines.length)complete();else showLine();
 }
 public function skip():Void {if(finished)return;if(skipDialogueThing!=null)skipDialogueThing();complete();}
 function resolveActor(speaker:String):Character
 {
  if(stage==null||speaker==null)return null;
  switch(speaker.toLowerCase()){
   case 'bf','boyfriend','player':return stage.boyfriend;
   case 'gf','girlfriend':return stage.gf!=null&&stage.gf.visible?stage.gf:stage.dad!=null&&stage.dad.curCharacter.startsWith('gf')?stage.dad:stage.gf;
   case 'dad','opponent':return stage.dad;
  }
  if(stage.boyfriend!=null&&stage.boyfriend.curCharacter==speaker)return stage.boyfriend;
  if(stage.dad!=null&&stage.dad.curCharacter==speaker)return stage.dad;
  if(stage.gf!=null&&stage.gf.curCharacter==speaker)return stage.gf;return null;
 }
 static function displayName(speaker:String):String
 {return switch(speaker==null?'':speaker.toLowerCase()){case 'bf','boyfriend','player':'Boyfriend';case 'gf','girlfriend':'Girlfriend';case 'dad','opponent':'Opponent';default:speaker==null?'':speaker;};}
 function positionBubble():Void
 {
  anchor.set(FlxG.initialWidth/2,FlxG.initialHeight*.65);
  if(anchorProvider!=null)anchorProvider(lines[currentText].speaker,anchor);
  else if(stage!=null)
  {
   var c=resolveActor(lines[currentText].speaker);
   if(c!=null){
    c.getScreenPosition(point,stage.camGame);var px=point.x+c.width*.5,py=point.y+c.height*.15;
    px=(px-stage.camGame.width/2)*stage.camGame.zoom+stage.camGame.width/2+stage.camGame.x;
    py=(py-stage.camGame.height/2)*stage.camGame.zoom+stage.camGame.height/2+stage.camGame.y;
    anchor.set((px-stage.camHUD.x-stage.camHUD.width/2)/stage.camHUD.zoom+stage.camHUD.width/2,(py-stage.camHUD.y-stage.camHUD.height/2)/stage.camHUD.zoom+stage.camHUD.height/2);
   }
  }
  var bx=FlxMath.bound(anchor.x-WIDTH/2,20,FlxG.initialWidth-WIDTH-20);
  var below=anchor.y-bodyHeight-36<24;
  var by=FlxMath.bound(below?anchor.y+48:anchor.y-bodyHeight-36,24,FlxG.initialHeight-bodyHeight-64);
  body.setPosition(Math.round(bx),Math.round(by));tail.flipY=below;tail.setPosition(FlxMath.bound(anchor.x-13,bx+24,bx+WIDTH-50),below?by-20:by+bodyHeight-4);tail.visible=below?anchor.y<by:anchor.y>by+bodyHeight-10;
  title.setPosition(bx+24,by+12);counter.setPosition(bx+WIDTH-120,by+14);
  for(i in 0...ROWS)rows[i].setPosition(bx+24,by+42+i*ROW_HEIGHT);hint.setPosition(24,FlxG.initialHeight-34);
 }
 override public function update(elapsed:Float):Void
 {
  if(finished||disposed)return;
  if(!started){started=true;if(lines.length==0){complete();return;}currentText=0;showLine();super.update(elapsed);return;}
  soundClock+=elapsed;
  if(typing){timer+=elapsed;var count=Std.int(timer/interval);if(count>0){timer-=count*interval;shown=Std.int(Math.min(total,shown+count));updateClips();if(shown>=total)reveal();else if(voice!=null&&soundClock>=.07){voice.play(true);soundClock=0;}}}
  positionBubble();
  if(acceptInput){if(Controls.instance.BACK){skip();return;}if(Controls.instance.ACCEPT){advance();if(finished)return;}}
  super.update(elapsed);
 }
 function restoreActor():Void
 {if(controlled&&actor!=null){actor.skipDance=actorSkip;actor.specialAnim=actorSpecial;if(!actorSkip&&!actorSpecial)actor.dance();}actor=null;controlled=false;}
 function complete():Void
 {if(finished)return;finished=true;typing=false;kill();restoreActor();var callback=finishThing;finishThing=null;if(callback!=null)callback();destroy();}
 override public function destroy():Void
 {
  if(disposed)return;disposed=true;restoreActor();
  for(sound in [voice,music])if(sound!=null){FlxG.sound.list.remove(sound);sound.destroy();}
  voice=music=null;finishThing=nextDialogueThing=skipDialogueThing=null;anchorProvider=null;
  if(probe!=null)probe.destroy();probe=null;anchor.put();point.put();lines=[];chunks=[];rows=[];clips=[];stage=null;super.destroy();
 }
}
