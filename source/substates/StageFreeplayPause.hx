package substates;

import states.editors.StageFreeplayState;
import backend.StageFreeplaySettings;
import flixel.input.keyboard.FlxKey;

/** Asset and binding browser for the chart-free session. No song/difficulty actions. */
class StageFreeplayPause extends MusicBeatSubstate
{
 var owner:StageFreeplayState;
 var heading:FlxText;
 var info:FlxText;
 var footer:FlxText;
 var rows:Array<FlxText>=[];
 var selected=0;
 var view='main';
 var all:Array<String>=[];
 var items:Array<String>=[];
 var filter='';
 var choose:String->Void;
 var side=1;
 var capturing=false;
 var cooldown=.15;
 var message='';
 public function new(owner:StageFreeplayState)
 {
  super();this.owner=owner;cameras=[owner.camHUD];
  add(new FlxSprite().makeGraphic(1280,720,0xBB000000));
  add(new backend.ui.FunkinMenuBackdrop('',0xFFEA71FD,1280,720));
  add(new FlxSprite(70,92).makeGraphic(1140,520,0x88000000));
  heading=text(38,20,1204,32);info=text(96,104,1088,19);footer=text(38,671,1204,16);
  for(i in 0...8)rows.push(text(104,153+i*55,1068,24));
  main();
 }
 function text(x:Float,y:Float,width:Float,size:Int):FlxText
 {
  var field=new FlxText(x,y,width,'',size);field.setFormat(Paths.font('vcr.ttf'),size,FlxColor.WHITE,LEFT,OUTLINE,FlxColor.BLACK);add(field);return field;
 }
 function main():Void
 {
  view='main';selected=0;capturing=false;message='';
  var p=ClientPrefs.data;
  items=['Resume','Player: '+p.stageFreeplayPlayer,'Opponent: '+p.stageFreeplayOpponent,'Support: '+p.stageFreeplaySupport,
   'Stage: '+p.stageFreeplayStage,'Player noteskin: '+p.stageFreeplayPlayerSkin,'Opponent noteskin: '+p.stageFreeplayOpponentSkin,
   'Animation keybinds','Reset health to 50%','Exit to Debug Menu'];
  refresh();
 }
 function refresh():Void
 {
  heading.text=view=='main'?'STAGE FREEPLAY - PAUSED':view=='bindings'?(side==0?'OPPONENT':'PLAYER')+' ANIMATION KEYBINDS':'CHOOSE '+message;
  info.text=view=='picker'?'Search: '+(filter==''?'type to filter':filter):view=='bindings'?'TAB: switch side   ENTER: bind   BACKSPACE: unbind   R: reset this character':
   'FREENOTE | Player presses: '+owner.playerPresses+' | Opponent presses: '+owner.opponentPresses;
  var first=Std.int(FlxMath.bound(selected-3,0,Math.max(0,items.length-8)));
  for(i in 0...rows.length)
  {
   var index=first+i;var field=rows[i];field.visible=index<items.length;
   if(!field.visible)continue;
   var label=items[index];
   if(view=='bindings')label+=' : '+StageFreeplaySettings.keyName(StageFreeplaySettings.bindings(side,owner.actor(side)).get(label));
   field.text=(index==selected?'> ':'  ')+label;
   field.color=index==selected?0xFFFFDF70:FlxColor.WHITE;
   // Long nested mod IDs still fit the same centered HUD region.
   field.size=label.length>58?16:label.length>42?20:24;
  }
  footer.text=capturing?'Press a key. ESC cancels; BACKSPACE removes the binding.':
   (view=='picker'?'UP/DOWN: select   ENTER: choose   ESC: back':view=='bindings'?'Each active action needs its own key. ENTER / ESC remain pause keys.':'UP/DOWN: select   ENTER: choose   ESC: resume');
  if(items.length==0)footer.text='No matching assets. BACKSPACE edits the search; ESC returns.';
  if(message!='' && view=='bindings')footer.text=message;
  if(items.length>0)footer.text+='  ['+(selected+1)+' / '+items.length+']';
 }
 function browse(title:String,values:Array<String>,current:String,onChoose:String->Void):Void
 {
  view='picker';all=values;items=values.copy();filter='';message=title;choose=onChoose;selected=Std.int(Math.max(0,items.indexOf(current)));refresh();
 }
 function pick(index:Int):Void
 {
  var p=ClientPrefs.data;
  switch(index)
  {
   case 0:close();
   case 1:browse('PLAYER',StageFreeplaySettings.catalog('characters'),p.stageFreeplayPlayer,function(v){p.stageFreeplayPlayer=v;owner.reloadScene();});
   case 2:browse('OPPONENT',StageFreeplaySettings.catalog('characters'),p.stageFreeplayOpponent,function(v){p.stageFreeplayOpponent=v;owner.reloadScene();});
   case 3:browse('SUPPORT',['None'].concat(StageFreeplaySettings.catalog('characters')),p.stageFreeplaySupport,function(v){p.stageFreeplaySupport=v;owner.reloadScene();});
   case 4:browse('STAGE',StageFreeplaySettings.catalog('stages'),p.stageFreeplayStage,function(v){p.stageFreeplayStage=v;owner.reloadScene();});
   case 5:browse('PLAYER NOTESKIN',StageFreeplaySettings.skins(),p.stageFreeplayPlayerSkin,function(v){p.stageFreeplayPlayerSkin=v;owner.applySkins();ClientPrefs.saveSettings();main();});
   case 6:browse('OPPONENT NOTESKIN',StageFreeplaySettings.skins(),p.stageFreeplayOpponentSkin,function(v){p.stageFreeplayOpponentSkin=v;owner.applySkins();ClientPrefs.saveSettings();main();});
   case 7:bindings();
   case 8:owner.health=1;main();
   case 9:owner.leave();
  }
 }
 function bindings():Void
 {
  view='bindings';message='';capturing=false;items=StageFreeplaySettings.animations(owner.actor(side));selected=0;refresh();
 }
 function capture(key:Int):Void
 {
  if(key==FlxKey.ESCAPE){capturing=false;message='';refresh();return;}
  var map=StageFreeplaySettings.bindings(side,owner.actor(side));var name=items[selected];
  if(key==FlxKey.BACKSPACE){map.remove(name);capturing=false;ClientPrefs.saveSettings();refresh();return;}
  if(StageFreeplaySettings.reserved(key)){message='That key is reserved for pause or menu controls.';refresh();return;}
  // Prevent one physical press from dispatching to both characters or multiple poses.
  for(otherSide in 0...2)
   for(other=>code in StageFreeplaySettings.bindings(otherSide,owner.actor(otherSide)))
    if(code==key && !(otherSide==side && other==name))
    {message='Already bound to '+(otherSide==0?'opponent ':'player ')+other+'. Unbind it first.';refresh();return;}
  map.set(name,key);capturing=false;message='';ClientPrefs.saveSettings();refresh();
 }
 override public function update(elapsed:Float):Void
 {
  super.update(elapsed);if(cooldown>0){cooldown-=elapsed;return;}
  if(capturing){var key=FlxG.keys.firstJustPressed();if(key>=0)capture(key);return;}
  if(FlxG.keys.justPressed.ESCAPE){if(view=='main')close();else main();return;}
  if(view=='bindings')
  {
   if(FlxG.keys.justPressed.TAB){side=1-side;bindings();return;}
   if(FlxG.keys.justPressed.R)
   {
    ClientPrefs.data.stageFreeplayBindings.remove((side==0?'opponent/':'player/')+owner.actor(side).curCharacter);
    StageFreeplaySettings.bindings(side,owner.actor(side));ClientPrefs.saveSettings();refresh();return;
   }
   if(FlxG.keys.justPressed.BACKSPACE && items.length>0){StageFreeplaySettings.bindings(side,owner.actor(side)).remove(items[selected]);ClientPrefs.saveSettings();refresh();return;}
  }
  if(view=='picker')
  {
   var key=FlxG.keys.firstJustPressed();var changed=false;
   if(key==FlxKey.BACKSPACE){filter=filter.substr(0,Std.int(Math.max(0,filter.length-1)));changed=true;}
   else if((key>=65 && key<=90)||(key>=48 && key<=57)||key==32||key==189||key==191)
   {filter+=key==189?'-':key==191?'/':String.fromCharCode(key).toLowerCase();changed=true;}
   if(changed){items=all.filter(function(value)return value.toLowerCase().contains(filter));selected=0;refresh();}
  }
  if(FlxG.keys.justPressed.UP){backend.ui.FunkinMenuBackdrop.scroll();selected=FlxMath.wrap(selected-1,0,Std.int(Math.max(0,items.length-1)));refresh();}
  if(FlxG.keys.justPressed.DOWN){backend.ui.FunkinMenuBackdrop.scroll();selected=FlxMath.wrap(selected+1,0,Std.int(Math.max(0,items.length-1)));refresh();}
  if(FlxG.keys.justPressed.ENTER && items.length>0)
  {
   if(view=='main')pick(selected);
   else if(view=='picker'){var callback=choose;callback(items[selected]);}
   else {capturing=true;message='';cooldown=.15;refresh();}
  }
 }
 override public function destroy():Void
 {
  choose=null;owner=null;items=[];all=[];rows=[];super.destroy();
 }
}
