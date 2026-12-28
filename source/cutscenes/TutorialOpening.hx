package cutscenes;

import objects.Character;

/** Base Tutorial entrance; all motion and cleanup belong to this scene. */
@:access(states.PlayState)
class TutorialOpening
{
 var state:PlayState;
 var bubble:DialogueBoxPsych;
 var done:Void->Void;
 var player:Character;
 var targetX:Float;
 var targetY:Float;
 var startX:Float;
 var angle:Float;
 var scaleX:Float;
 var scaleY:Float;
 var skipDance:Bool;
 var special:Bool;
 var pausedAnim:Bool;
 var freeze:Bool;
 var view:DialogueView;
 var canPause:Bool;
 var elapsed=0.;
 var walking=true;
 var useWalk=false;
 var ended=false;
 public static function shouldPlay(state:PlayState):Bool
 {
  return PlayState.SONG != null && Paths.formatToSongPath(PlayState.SONG.song)=='tutorial' && BaseGameDialogue.isBaseSong() && !PlayState.seenCutscene
   && !PlayState.chartingMode && !state.chartTestMode && PlayState.startOnTime<=0
   && !Std.isOfType(state,states.editors.ChartRenderPlayState);
 }
 public function new(state:PlayState,done:Void->Void)
 {
  this.state=state;this.done=done;player=state.boyfriend;
  targetX=player.x;targetY=player.y;angle=player.angle;scaleX=player.scale.x;scaleY=player.scale.y;
  skipDance=player.skipDance;special=player.specialAnim;pausedAnim=player.animPaused;
  freeze=state.freezeCamera;canPause=state.canPause;view=new DialogueView([state.uiGroup,state.comboGroup,state.noteGroup]);
  state.freezeCamera=true;state.inCutscene=true;state.canPause=false;
  var friend=state.dad;
  state.camFollow.setPosition((targetX+player.width*.5+friend.x+friend.width*.5)/2,Math.min(targetY,friend.y)+250);
  state.camGame.snapToTarget();
  startX=state.camGame.scroll.x+state.camGame.viewMarginRight+player.width+100;
  player.x=startX;player.skipDance=true;player.specialAnim=true;player.animPaused=false;
  useWalk=player.hasAnimation('walk');
  if(useWalk)player.playAnim('walk',true);else player.dance();
  player.skipDance=true;player.specialAnim=true;
  var file=BaseGameDialogue.load('tutorial');
  if(file.dialogue.length==0)file={dialogue:[{speaker:'gf',text:'Welcome to the stage, Boyfriend. Ready to learn the rhythm?'}]};
  bubble=new DialogueBoxPsych(file);bubble.cameras=[state.camHUD];state.psychDialogue=bubble;
  bubble.nextDialogueThing=state.startNextDialogue;bubble.skipDialogueThing=state.skipDialogue;
  bubble.finishThing=finish;state.add(bubble);
 }
 public function update(delta:Float):Void
 {
  if(ended||!walking||state.paused)return;
  elapsed+=delta;var progress=Math.min(1,elapsed/1.9);
  player.x=FlxMath.lerp(startX,targetX,FlxEase.sineOut(progress));
  if(useWalk){if(player.isAnimationFinished())player.playAnim('walk',true);}
  else {
   // Characters without a walk cycle use a small procedural step/bob.
   var fade=1-progress;player.y=targetY-Math.abs(Math.sin(elapsed*14))*9*fade;
   player.angle=angle+Math.sin(elapsed*14)*3*fade;
   player.scale.set(scaleX*(1+Math.sin(elapsed*28)*.015*fade),scaleY*(1-Math.sin(elapsed*28)*.015*fade));
  }
  if(progress>=1)restorePlayer();
 }
 function restorePlayer():Void
 {
  if(!walking)return;walking=false;
  player.setPosition(targetX,targetY);player.angle=angle;player.scale.set(scaleX,scaleY);
  player.skipDance=skipDance;player.specialAnim=special;player.animPaused=pausedAnim;
  if(!special&&!skipDance)player.dance();
 }
 function finish():Void
 {
  if(ended)return;ended=true;restorePlayer();
  state.remove(bubble);state.psychDialogue=null;state.tutorialOpening=null;
  state.freezeCamera=freeze;view.restore();view=null;state.canPause=canPause;state.inCutscene=false;
  var next=done;done=null;state=null;player=null;bubble=null;if(next!=null)next();
 }
 public function destroy():Void
 {
  if(ended)return;ended=true;restorePlayer();
  state.freezeCamera=freeze;view.restore();view=null;state.canPause=canPause;
  if(bubble!=null){state.remove(bubble);bubble.finishThing=null;bubble.destroy();state.psychDialogue=null;}
  done=null;state=null;player=null;bubble=null;
 }
}
