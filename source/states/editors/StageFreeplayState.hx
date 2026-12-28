package states.editors;

import backend.Song;
import backend.StageData;
import backend.StageFreeplayInput;
import backend.StageFreeplaySettings;
import flixel.input.keyboard.FlxKey;
import openfl.events.KeyboardEvent;
import objects.Character;
import objects.StrumNote;
import substates.StageFreeplayPause;

@:access(states.PlayState)
class StageFreeplayState extends PlayState
{
 var input = new StageFreeplayInput();
 var ownedSong:backend.Song.SwagSong;
 public var playerPresses=0;
 public var opponentPresses=0;
 var held:Array<Map<Int,Float>> = [[],[]];
 var previous:Array<String> = ['', ''];
 var releaseTime:Array<Float> = [0.,0.];
 var sequence=0.;
 var sessionStarted=false;
 public var recoveredSession(default,null)=false;
 var resetRequested:Bool;
 public function new(resetRequested:Bool=false){super();stageFreeplayMode=true;this.resetRequested=resetRequested;}
 override public function create():Void
 {
  recoveredSession=StageFreeplaySettings.beginSession(resetRequested);sessionStarted=true;
  if(FlxG.sound.music != null){FlxG.sound.music.stop();FlxG.sound.music.destroy();FlxG.sound.music=null;}
  var p=ClientPrefs.data;
  ownedSong={song:'FREENOTE',notes:[],events:[],bpm:120,needsVoices:false,speed:1,offset:0,
   player1:p.stageFreeplayPlayer,player2:p.stageFreeplayOpponent,gfVersion:p.stageFreeplaySupport=='None'?'gf':p.stageFreeplaySupport,
   stage:p.stageFreeplayStage,format:'psych_v1'};
  PlayState.SONG=ownedSong;Song.chartPath=null;Song.loadedSongName='freenote';PlayState.isStoryMode=false;PlayState.chartingMode=false;PlayState.seenCutscene=true;PlayState.startOnTime=0;PlayState.prevCamFollow=null;
  StageData.loadDirectory(ownedSong);LoadingState.loadNextDirectory();
  super.create();
  #if (LUA_ALLOWED || HSCRIPT_ALLOWED)
  if(recoveredSession) addTextToDebug('Stage Freeplay recovered with the default scene. Your keybinds and other settings were kept.',FlxColor.YELLOW);
  #end
  practiceMode=true;cpuControlled=false;instakillOnMiss=false;canResync=false;allowDebugKeys=false;canReset=false;
  health=1;camGame.followLerp=.04;
  if(p.stageFreeplaySupport=='None' && gf!=null) gf.visible=false;
  timeTxt.text='FREENOTE';timeTxt.alpha=1;timeTxt.visible=true;timeBar.visible=false;updateTime=false;botplayTxt.visible=false;
  applySkins();
  input.prime(pressed());
  FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN,freeKeyDown);
  FlxG.stage.addEventListener(KeyboardEvent.KEY_UP,freeKeyUp);
  FlxG.stage.window.onClose.add(freeWindowClose);
  #if DISCORD_ALLOWED DiscordClient.changePresence('Stage Freeplay','FREENOTE'); #end
 }
 override public function generateSong():Void
 {
  // Allocate only the empty containers PlayState's scene and scripts expect.
  // No Song.getChart, Paths.inst, Paths.voices, or loading-screen audio preloads.
  songSpeed=1;curSong='FREENOTE';
  vocals=new FlxSound();opponentVocals=new FlxSound();inst=new FlxSound();
  FlxG.sound.list.add(vocals);FlxG.sound.list.add(opponentVocals);FlxG.sound.list.add(inst);
  notes=new objects.NoteGroup();noteGroup.add(notes);generatedMusic=true;
 }
 override public function startCountdown():Bool
 {
  if(startedCountdown) return false;
  skipArrowStartTween=true;generateStaticArrows(0);generateStaticArrows(1);
  startedCountdown=true;startingSong=false;canPause=true;Conductor.songPosition=0;return true;
 }
 override function startSong():Void {}
 override public function finishSong(?ignoreNoteOffset:Bool=false):Void {}
 override public function endSong():Bool return false;
 override function doDeathCheck(?skipHealthCheck:Bool=false):Bool return false;
 public static function pressed():Array<Int> return [for(key in FlxG.keys.getIsDown()) cast key.ID];
 function freeKeyDown(event:KeyboardEvent):Void {if(!paused)input.press(event.keyCode);}
 function freeKeyUp(event:KeyboardEvent):Void {input.release(event.keyCode);}
 function freeWindowClose():Void
 {
  if(sessionStarted){StageFreeplaySettings.endSession();sessionStarted=false;}
 }
 public function actor(side:Int):Character return side == 0 ? dad : boyfriend;
 public function applySkins():Void
 {
  var options=StageFreeplaySettings.skins();
  for(side in 0...2)
  {
   var name=side==0?ClientPrefs.data.stageFreeplayOpponentSkin:ClientPrefs.data.stageFreeplayPlayerSkin;
   if(!options.contains(name)) name='Default';
   var texture=StageFreeplaySettings.texture(name);
   for(note in (side==0?opponentStrums.members:playerStrums.members)){note.texture=texture;note.playAnim('static',true);}
  }
 }
 function controllable(side:Int):Bool
 {
  var target=actor(side);var group=side==0?dadGroup:boyfriendGroup;
  return target!=null && target.exists && target.visible && target.alpha>0 && group.visible && group.alpha>0;
 }
 public function applyPress(side:Int,name:String):Void
 {
  var target=actor(side);if(paused || !controllable(side) || !target.hasAnimation(name)) return;
  target.skipDance=true;target.specialAnim=false;target.playAnim(name,true);target.holdTimer=0;
  previous[side]=name;releaseTime[side]=0;
  var lane=['singLEFT','singDOWN','singUP','singRIGHT'].indexOf(name);
  if(lane>=0)
  {
   var strum=(side==0?opponentStrums:playerStrums).members[lane];strum.playAnim('confirm',true);strum.resetAnim=.15;
   spawnNoteSplash(strum.x,strum.y,lane,null,strum);
  }
  health=FlxMath.bound(health+(side==0?-.04:.04),0,2);
  if(side==0)opponentPresses++;else{playerPresses++;songScore+=350;combo++;}
  updateScoreText();
 }
 override public function update(elapsed:Float):Void
 {
  if(FlxG.keys.justPressed.ESCAPE || FlxG.keys.justPressed.ENTER){openPauseMenu();return;}
  if(paused) return;
  Conductor.songPosition+=elapsed*1000;
  characterFloat.beforeUpdate();
  callOnScripts('onUpdate',[elapsed]);
  updateStageScene(elapsed);
  var keys=pressed();var edges=input.drain();
  var maps=[for(side in 0...2)controllable(side)?StageFreeplaySettings.bindings(side,actor(side)):new Map<String,Int>()];
  for(side in 0...2)for(key in held[side].keys())if(!keys.contains(key))held[side].remove(key);
  for(action in StageFreeplayInput.route(edges,maps))
  {if(keys.contains(action.key))held[action.side].set(action.key,++sequence);applyPress(action.side,action.animation);}
  for(side in 0...2)
  {
   if(!controllable(side)){held[side].clear();previous[side]='';continue;}
   var target=actor(side);var map=maps[side];
   var latest=-1;var priority=-1.;
   for(key=>order in held[side])if(order>priority){latest=key;priority=order;}
   if(latest>=0)
   {
    for(name=>key in map)if(key==latest && name!=previous[side])
    {target.skipDance=true;target.specialAnim=false;target.playAnim(name,true);previous[side]=name;break;}
    releaseTime[side]=0;
   }
   else if(previous[side]!='')
   {
    releaseTime[side]+=elapsed;
    if(releaseTime[side]>=.15){target.skipDance=false;target.specialAnim=false;target.dance();previous[side]='';}
   }
  }
  health=FlxMath.bound(health,0,2);
  updateIconsScale(elapsed);updateIconsPosition();
  if(jasperHud!=null)jasperHud.refresh(songScore,combo,0,-1,health,healthBar.bounds.max);
  timeTxt.text='FREENOTE';
  updateFloatingCharacters(elapsed);
  callOnScripts('onUpdatePost',[elapsed]);
 }
 override function openPauseMenu():Void
 {
  paused=true;persistentUpdate=false;persistentDraw=true;
  for(side in 0...2){held[side].clear();previous[side]='';actor(side).skipDance=false;actor(side).specialAnim=false;actor(side).dance();}
  for(strum in strumLineNotes){strum.playAnim('static',true);strum.resetAnim=0;}
  openSubState(new StageFreeplayPause(this));
 }
 override function closeSubState():Void
 {
  super.closeSubState();persistentUpdate=true;paused=false;input.prime(pressed());
 }
 public function reloadScene():Void
 {
  ClientPrefs.saveSettings();FlxTransitionableState.skipNextTransIn=true;FlxTransitionableState.skipNextTransOut=true;MusicBeatState.switchState(new StageFreeplayState());
 }
 public function leave():Void
 {
  ClientPrefs.saveSettings();FlxG.sound.playMusic(Paths.music('freakyMenu'));MusicBeatState.switchState(new MasterEditorMenu());
 }
 override public function destroy():Void
 {
  FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN,freeKeyDown);
  FlxG.stage.removeEventListener(KeyboardEvent.KEY_UP,freeKeyUp);
  FlxG.stage.window.onClose.remove(freeWindowClose);
  input.prime([]);held[0].clear();held[1].clear();super.destroy();
  if(PlayState.SONG==ownedSong){PlayState.SONG=null;Song.loadedSongName=null;Song.chartPath=null;}ownedSong=null;
  freeWindowClose();
 }
}
