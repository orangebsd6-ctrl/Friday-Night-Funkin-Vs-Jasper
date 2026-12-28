package states;

import backend.PlayerRoster;
import backend.PlayerRoster.PlayerEntry;
import objects.charselect.CharacterSelectView;

private typedef SelectFolder={var mod:String;var name:String;var pages:Array<Array<PlayerEntry>>;}

/** V-Slice presentation with Jasper's per-mod player roster. */
class CharacterSelectState extends MusicBeatState
{
 var folders:Array<SelectFolder>=[];
 var folderIndex=0;var pageIndex=0;var selected=4;
 var fromMain:Bool;
 var confirming=false;var confirmTime=0.;var clock=0.;var lastBeat=-1;
 var previewDelay=0.;
 var oldMusic:FlxSound;
 var music:FlxSound;
 var effects:Array<FlxSound>=[];
 var hold=0.;var repeat=0.;var heldDirection=0;
 public var view(default,null):CharacterSelectView;
 public function new(fromMain:Bool=false){super();this.fromMain=fromMain;}
 override public function create():Void
 {
  super.create();Mods.setDebugAllMods(false);FlxG.mouse.visible=false;
  FlxG.camera.bgColor=0xFF153039;FlxG.camera.follow(null);
  oldMusic=FlxG.sound.music;if(oldMusic!=null)oldMusic.pause();
  PlayerRoster.refresh();
  if(PlayerRoster.selectedPlayable()==null)
  {
   MusicBeatState.switchState(new ErrorState('NO PLAYABLE CHARACTERS\nTurn on Playable Character in the Character Editor and save.\nACCEPT: Character Editor   BACK: Main Menu',
    function()MusicBeatState.switchState(new states.editors.CharacterEditorState('bf')),
    function()MusicBeatState.switchState(new MainMenuState())));return;
  }
  buildFolders();restoreSelection();
  view=new CharacterSelectView();add(view);refreshPage();showPreview();
  layoutCamera();FlxG.signals.gameResized.add(resized);
  music=new FlxSound().loadEmbedded(Paths.music('charSelect/stayFunky'),true);FlxG.sound.list.add(music);music.volume=.7;music.play();
  for(name in ['CS_select','CS_confirm','CS_locked','CS_Lights'])
  {var sound=new FlxSound().loadEmbedded(Paths.sound('charSelect/'+name));FlxG.sound.list.add(sound);effects.push(sound);}
  effects[3].play(true);FlxG.camera.fade(FlxColor.BLACK,.65,true);
 }
 function layoutCamera():Void
 {
  var cam=FlxG.camera;cam.setSize(FlxG.width,FlxG.height);cam.zoom=Math.min(FlxG.width/1280,FlxG.height/720);cam.scroll.set((1280-FlxG.width)/2,(720-FlxG.height)/2);
 }
 function resized(w:Int,h:Int):Void layoutCamera();
 function buildFolders():Void
 {
  var base:Array<PlayerEntry>=[];var mods:Array<String>=[];
  for(entry in PlayerRoster.entries)if(entry.key!='')
  {
   if(entry.mod=='')base.push(entry);else if(!mods.contains(entry.mod))mods.push(entry.mod);
  }
  var first:Array<PlayerEntry>=[for(i in 0...9)null];
  for(entry in base)if(entry.character=='bf')first[4]=entry;else if(entry.character=='pico-playable'||(entry.character=='pico'&&first[3]==null))first[3]=entry;
  var pages=[first];appendPages(pages,base.filter(entry->entry!=first[3]&&entry!=first[4]));
  folders.push({mod:'',name:'Base Game',pages:pages});
  for(mod in mods)
  {
   var pages:Array<Array<PlayerEntry>>=[];appendPages(pages,PlayerRoster.entries.filter(entry->entry.mod==mod));
   if(pages.length>0)folders.push({mod:mod,name:mod,pages:pages});
  }
 }
 static function appendPages(pages:Array<Array<PlayerEntry>>,entries:Array<PlayerEntry>):Void
 {
  for(p in 0...PlayerRoster.pageCount(entries.length))
  {var page=PlayerRoster.page(entries,p);while(page.length<9)page.push(null);pages.push(page);}
 }
 function restoreSelection():Void
 {
  var preferred=PlayerRoster.selectedPlayable();
  for(f in 0...folders.length)for(p in 0...folders[f].pages.length)for(i in 0...9)
  {
   var e=folders[f].pages[p][i];if(e!=null&&preferred!=null&&e.key==preferred.key){folderIndex=f;pageIndex=p;selected=i;return;}
  }
 }
 function entries():Array<PlayerEntry> return folders[folderIndex].pages[pageIndex];
 function current():PlayerEntry return entries()[selected];
 function refreshPage():Void
 {
  var f=folders[folderIndex];view.setPage(entries(),f.name,pageIndex,f.pages.length);view.cursor(selected,true);
 }
 function showPreview():Void {previewDelay=0;view.showEntry(current());}
 function move(dx:Int,dy:Int):Void
 {
  selected=FlxMath.wrap(Std.int(selected/3)+dy,0,2)*3+FlxMath.wrap(selected%3+dx,0,2);
  view.cursor(selected);previewDelay=.12;effects[0].play(true);
 }
 function changePage(delta:Int):Void
 {
  pageIndex=FlxMath.wrap(pageIndex+delta,0,folders[folderIndex].pages.length-1);refreshPage();previewDelay=.12;effects[0].play(true);
 }
 function changeFolder(delta:Int):Void
 {
  folderIndex=FlxMath.wrap(folderIndex+delta,0,folders.length-1);pageIndex=0;selected=folderIndex==0?4:0;refreshPage();previewDelay=.12;effects[0].play(true);
 }
 function accept():Void
 {
  if(confirming)return;
  if(current()==null){view.deny();effects[2].play(true);return;}
  showPreview();confirming=true;confirmTime=0;view.confirm();effects[1].play(true);
 }
 function cancelConfirm():Void
 {
  confirming=false;confirmTime=0;view.cancelConfirm();music.volume=.7;
  #if FLX_PITCH music.pitch=1; #end
 }
 function finish():Void
 {
  ClientPrefs.data.selectedPlayer=current().key;ClientPrefs.saveSettings();MusicBeatState.switchState(new FreeplayState());
 }
 #if MODS_ALLOWED
 function openEditor():Void
 {
  var e=current();if(e!=null)MusicBeatState.switchState(new states.editors.PlayerEditorState(e));
 }
 #end
 override public function update(elapsed:Float):Void
 {
  if(view==null){super.update(elapsed);return;}
  clock+=elapsed;var beat=Std.int(clock/.666666667);if(beat!=lastBeat){lastBeat=beat;view.dance();}
  if(confirming)
  {
   if(controls.BACK){cancelConfirm();super.update(elapsed);return;}
   confirmTime+=elapsed;music.volume=.7*Math.max(0,1-confirmTime/1.4);
   #if FLX_PITCH music.pitch=Math.max(.1,1-confirmTime/1.7); #end
   if(confirmTime>=1.5){finish();return;}
  }
  else
  {
   if(controls.BACK){MusicBeatState.switchState(fromMain?new MainMenuState():new FreeplayState());return;}
   #if MODS_ALLOWED
   if(FlxG.keys.justPressed.F2){openEditor();return;}
   #end
   if(FlxG.keys.justPressed.R){var previous=ClientPrefs.data.selectedPlayer;ClientPrefs.data.selectedPlayer='';restoreSelection();ClientPrefs.data.selectedPlayer=previous;refreshPage();showPreview();}
   else if(FlxG.keys.justPressed.Q)changeFolder(-1);
   else if(FlxG.keys.justPressed.E)changeFolder(1);
   else if(FlxG.keys.justPressed.PAGEUP)changePage(-1);
   else if(FlxG.keys.justPressed.PAGEDOWN)changePage(1);
   else
   {
    var direction=controls.UI_LEFT?-1:controls.UI_RIGHT?1:controls.UI_UP?-3:controls.UI_DOWN?3:0;
    var edge=controls.UI_LEFT_P||controls.UI_RIGHT_P||controls.UI_UP_P||controls.UI_DOWN_P;
    if(direction==0){hold=0;repeat=0;heldDirection=0;}
    else
    {
     if(direction!=heldDirection||edge){heldDirection=direction;hold=0;repeat=0;move(direction==-1?-1:direction==1?1:0,direction==-3?-1:direction==3?1:0);}
     else {hold+=elapsed;if(hold>.35){repeat+=elapsed;if(repeat>=.11){repeat%=.11;move(direction==-1?-1:direction==1?1:0,direction==-3?-1:direction==3?1:0);}}}
    }
   }
   if(FlxG.mouse.justMoved)FlxG.mouse.visible=true;
   if(FlxG.mouse.justPressed)for(i in 0...9)if(FlxG.mouse.overlaps(view.cells[i]))
   {if(selected==i)accept();else{selected=i;view.cursor(selected);previewDelay=.12;effects[0].play(true);}break;}
   if(controls.ACCEPT)accept();
   if(previewDelay>0){previewDelay-=elapsed;if(previewDelay<=0)showPreview();}
  }
  super.update(elapsed);
 }
 override public function destroy():Void
 {
  FlxG.signals.gameResized.remove(resized);
  if(music!=null){FlxG.sound.list.remove(music,true);music.destroy();music=null;}
  for(sound in effects){FlxG.sound.list.remove(sound,true);sound.destroy();}effects=[];
  if(oldMusic!=null&&oldMusic==FlxG.sound.music){oldMusic.resume();oldMusic=null;}
  FlxG.camera.zoom=1;super.destroy();folders=[];view=null;
 }
}
