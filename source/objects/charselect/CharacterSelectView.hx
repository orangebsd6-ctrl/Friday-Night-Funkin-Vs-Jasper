package objects.charselect;

import backend.PlayerRoster;
import backend.PlayerRoster.PlayerEntry;
import objects.Character;
import objects.HealthIcon;
import flixel.graphics.frames.FlxAtlasFrames;

/** H-Slice+JS / V-Slice composition. See assets/shared/data/charSelect/NOTICE.txt. */
class CharacterSelectView extends FlxSpriteGroup
{
 public var cells:Array<FlxSprite>=[];
 public var iconGroup:FlxSpriteGroup;
 public var preview:Character;
 public var activeKey(default,null):String;
 public var actorKind(default,null):String;
 public var title:FlxText;
 public var folder:FlxText;
 public var pageLabel:FlxText;
 var actors:FlxSpriteGroup;
 var nameArt:FlxSprite;
 var cursors:Array<FlxSprite>=[];
 var accepted:FlxSprite;
 var denied:FlxSprite;
 var previewAssets:Array<String>=[];
 var iconAssets:Array<String>=[];
 var targetX=562.;var targetY=256.;var clock=0.;
 #if flxanimate
 public var player:CharacterSelectAtlas;
 public var partner:CharacterSelectAtlas;
 #end
 public function new()
 {
  super();artSprite('charSelectBG',-153,-140);
  #if flxanimate
  var crowd=new CharacterSelectAtlas('crowd',true);add(crowd);
  var stage=new CharacterSelectAtlas('charSelectStage',true);stage.setPosition(-2,1);add(stage);
  #end
  artSprite('curtains',-212,-99);artSprite('charLight',800,250);artSprite('charLight',180,240);
  actors=new FlxSpriteGroup();add(actors);
  #if flxanimate
  var speakers=new CharacterSelectAtlas('charSelectSpeakers',true);speakers.x=-10;speakers.scale.set(1.05,1.05);add(speakers);
  #end
  artSprite('foregroundBlur',-125,170).blend=MULTIPLY;
  #if flxanimate
  var bar=new CharacterSelectAtlas('barThing',true);bar.scale.x=2.5;bar.blend=MULTIPLY;add(bar);
  #end
  sparrow('dipshitBlur','CHOOSE vertical offset instance 1',419,-65,true).blend=ADD;
  sparrow('dipshitBacking','CHOOSE horizontal offset instance 1',423,-17,true).blend=ADD;
  artSprite('chooseDipshit',426,-13);
  nameArt=artSprite('boyfriendNametag',0,0);nameArt.scale.set(.77,.77);nameArt.updateHitbox();centerName();
  title=text(815,63,380,33);title.alignment=CENTER;title.visible=false;
  folder=text(420,633,410,19);folder.alignment=CENTER;
  pageLabel=text(420,661,410,14);pageLabel.alignment=CENTER;
  var help=text(30,696,1220,13);help.alignment=CENTER;
  help.text='ARROWS: SELECT   ENTER: CONFIRM   ESC: BACK   Q/E: MOD   PGUP/DN: PAGE   R: DEFAULT PLAYER   F2: PLAYER EDITOR';
  iconGroup=new FlxSpriteGroup();add(iconGroup);
  for(i in 0...9)
  {
   var hit=new FlxSprite(450+i%3*107,120+Std.int(i/3)*127).makeGraphic(128,128,FlxColor.TRANSPARENT);cells.push(hit);add(hit);
  }
  for(color in [0xFF3C74F7,0xFF3EBBFF,0xFFFFCC00])
  {
   var cursor=artSprite('charSelector',targetX,targetY);cursor.color=color;
   if(cursors.length<2)cursor.blend=SCREEN;cursors.push(cursor);
  }
  accepted=sparrow('charSelectorConfirm','cursor ACCEPTED instance 1',0,0,true);accepted.visible=false;
  denied=sparrow('charSelectorDenied','cursor DENIED instance 1',0,0,false);denied.visible=false;
  denied.animation.finishCallback=function(_){denied.visible=false;};
 }
 static function atlas(key:String):FlxAtlasFrames
 {
  var path=Paths.getPath('images/charSelect/hslice/'+key+'.xml',TEXT);
  return FlxAtlasFrames.fromSparrow(Paths.image('charSelect/hslice/'+key),#if sys File.getContent(path) #else openfl.Assets.getText(path) #end);
 }
 function artSprite(key:String,x:Float,y:Float):FlxSprite
 {
  var s=new FlxSprite(x,y).loadGraphic(Paths.image('charSelect/hslice/'+key));s.antialiasing=ClientPrefs.data.antialiasing;add(s);return s;
 }
 function sparrow(key:String,prefix:String,x:Float,y:Float,loop:Bool):FlxSprite
 {
  var s=new FlxSprite(x,y);s.frames=atlas(key);s.animation.addByPrefix('idle',prefix,24,loop);s.animation.play('idle');s.antialiasing=ClientPrefs.data.antialiasing;add(s);return s;
 }
 function text(x:Float,y:Float,width:Float,size:Int):FlxText
 {
  var s=new FlxText(x,y,width,'',size);s.setFormat(Paths.font('vcr.ttf'),size,FlxColor.WHITE,LEFT,OUTLINE,0xFF092C35);add(s);return s;
 }
 function centerName():Void {nameArt.setPosition(1008-nameArt.width/2,100-nameArt.height/2);}
 static function pins():Array<String> return Paths.localTrackedAssets.copy();
 static function additions(before:Array<String>):Array<String> return Paths.localTrackedAssets.filter(key->!before.contains(key));
 static function release(keys:Array<String>):Void {for(key in keys)Paths.localTrackedAssets.remove(key);Paths.trimAssetCache();}
 public function setPage(entries:Array<PlayerEntry>,caption:String,page:Int,count:Int):Void
 {
  for(child in iconGroup.members)if(child!=null)child.destroy();iconGroup.clear();release(iconAssets);
  var before=pins();
  for(i in 0...9)
  {
   var entry=entries[i];var x=450+i%3*107;var y=120+Std.int(i/3)*127;var icon:FlxSprite;
   if(entry==null)
   {
    icon=new FlxSprite(x,y);icon.frames=atlas('locks');icon.animation.addByPrefix('idle','LOCK FULL 1 instance 1',24,false);icon.animation.play('idle');icon.animation.pause();icon.color=0xFF31B9CD;
   }
   else if(PlayerRoster.selectionArt(entry)=='bf'||PlayerRoster.selectionArt(entry)=='pico')
   {
    var art=PlayerRoster.selectionArt(entry);
    icon=new FlxSprite(x,y);icon.frames=atlas(art+'Icon');icon.animation.addByPrefix('idle',art=='bf'?'boyfriend icon instance 1':'Pico Icon instance 1',24,true);icon.animation.play('idle');
   }
   else
   {
    try{icon=PlayerRoster.inMod(entry.mod,()->new HealthIcon(entry.icon,true));}catch(e:Dynamic){icon=new HealthIcon('face',true);}
    icon.setGraphicSize(100,100);icon.updateHitbox();icon.setPosition(x+14,y+14);
   }
   icon.antialiasing=false;iconGroup.add(icon);
  }
  iconAssets=additions(before);folder.size=caption.length>34?13:19;folder.text='< '+caption.toUpperCase()+' >';pageLabel.text='PAGE '+(page+1)+' / '+count;
 }
 public function cursor(index:Int,snap:Bool=false):Void
 {
  targetX=452+index%3*107;targetY=128+Std.int(index/3)*127;
  if(snap)for(s in cursors)s.setPosition(targetX,targetY);
  accepted.visible=false;denied.visible=false;for(s in cursors)s.visible=true;
 }
 public function showEntry(entry:PlayerEntry):Void
 {
  var kind=PlayerRoster.selectionArt(entry);
  var key=entry==null?'locked':entry.key;
  if(key!=activeKey||kind!=actorKind)
  {
   for(child in actors.members)if(child!=null)child.destroy();actors.clear();preview=null;
   #if flxanimate
   player=null;partner=null;
   #end
   release(previewAssets);var before=pins();
   #if flxanimate
   if(kind!='locked'){partner=new CharacterSelectAtlas(kind=='pico'?'neneChill':'gfChill');actors.add(partner);}
   if(kind!='custom'){player=new CharacterSelectAtlas(kind=='locked'?'lockedChill':kind+'Chill');actors.add(player);player.playPose('slidein');}
   #else
   if(kind=='bf'||kind=='pico')actors.add(new FlxSprite(820,230).loadGraphic(Paths.image('charSelect/hslice/'+kind+'Chill')));
   #end
   if(kind=='custom')
   {
    try
    {
     preview=PlayerRoster.inMod(entry.mod,()->new Character(0,0,entry.character,true,true));
     preview.refreshAtlasBounds();var scale=Math.min(1,Math.min(345/Math.max(1,preview.width),390/Math.max(1,preview.height)));
     preview.scale.scale(scale);preview.updateHitbox();preview.setPosition(1010-preview.width/2,607-preview.height);actors.add(preview);
    }
    catch(e:Dynamic){if(preview!=null)preview.destroy();preview=null;trace('Character selection preview: '+e);}
   }
   previewAssets=additions(before);activeKey=key;actorKind=kind;
  }
  nameArt.visible=kind=='bf'||kind=='pico'||kind=='locked';title.visible=!nameArt.visible;
  if(nameArt.visible)
  {
   nameArt.loadGraphic(Paths.image('charSelect/hslice/'+(kind=='bf'?'boyfriend':kind=='pico'?'pico':'locked')+'Nametag'));
   nameArt.scale.set(.77,.77);nameArt.updateHitbox();centerName();
  }
  title.text=entry==null?'LOCKED':entry.name.toUpperCase();title.size=title.text.length>21?21:33;
 }
 public function confirm():Void
 {
  accepted.setPosition(targetX-2,targetY-4);accepted.visible=true;accepted.animation.play('idle',true);for(s in cursors)s.visible=false;
  #if flxanimate
  if(player!=null)player.playPose('select');if(partner!=null)partner.playPose('confirm');
  #end
  if(preview!=null&&preview.hasAnimation('hey'))preview.playAnim('hey',true);
 }
 public function cancelConfirm():Void
 {
  accepted.visible=false;for(s in cursors)s.visible=true;
  #if flxanimate
  if(player!=null)player.playPose('deselect');if(partner!=null)partner.playPose('deselect');
  #end
 }
 public function deny():Void
 {
  denied.setPosition(targetX-2,targetY-4);denied.visible=true;denied.animation.play('idle',true);
  #if flxanimate
  if(player!=null)player.playPose('cannot select Label');
  #end
 }
 public function dance():Void
 {
  #if flxanimate
  if(player!=null)player.dance();if(partner!=null)partner.dance();
  #end
  if(preview!=null&&!preview.skipDance)preview.dance();
 }
 override public function update(elapsed:Float):Void
 {
  clock+=elapsed;
  for(i in 0...cursors.length)
  {
   var s=cursors[i];var amount=1-Math.exp(-elapsed*(i==2?25:i==1?14:9));
   s.x=FlxMath.lerp(s.x,targetX,amount);s.y=FlxMath.lerp(s.y,targetY,amount);
  }
  cursors[2].color=FlxColor.interpolate(0xFFFFFF00,0xFFFFCC00,(Math.sin(clock*10)+1)/2);super.update(elapsed);
 }
 override public function destroy():Void
 {
  super.destroy();release(previewAssets);release(iconAssets);preview=null;cells=[];cursors=[];
  #if flxanimate
  player=null;partner=null;
  #end
 }
}
