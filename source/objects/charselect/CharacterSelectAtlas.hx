package objects.charselect;

#if flxanimate
/** V-Slice selector timelines, retaining their authored stage transforms. */
class CharacterSelectAtlas extends flxanimate.PsychFlxAnimate
{
 public var pose(default,null):String='';
 var sceneLoop:Bool;
 var rootSymbol:String;
 var labels:Array<String>;
 public function new(key:String, sceneLoop:Bool=false)
 {
  super(0,0);this.sceneLoop=sceneLoop;
  Paths.loadAnimateAtlas(this,'charSelect/hslice/'+key);
  rootSymbol=anim.stageInstance.symbol.name;
  labels=anim.symbolDictionary.get(rootSymbol).getFrameLabelNames();
  antialiasing=ClientPrefs.data.antialiasing;
  anim.onComplete.add(function()
  {
   if(this.sceneLoop)anim.play('',true);
   else if(pose=='slidein'||pose=='slidein idle point'||pose=='deselect')playPose('idle');
  });
  if(sceneLoop)anim.play('',true);else playPose('idle');
 }
 public function playPose(name:String,loop:Bool=false):Bool
 {
  // Indexed animations have their own generated timeline. Read labels from the
  // original exported root, so switching out of idle still finds select/slidein.
  if(!labels.contains(name))return false;
  var frame=anim.symbolDictionary.get(rootSymbol).getFrameLabel(name);
  if(anim.getByName(name)==null)addAnimationBySymbolIndices(name,rootSymbol,frame.getFrameIndices(),24,loop);
  pose=name;anim.play(name,true);anim.curInstance.matrix.copyFrom(anim.stageInstance.matrix);return true;
 }
 public function dance():Void {if(pose=='idle'&&anim.finished)playPose('idle');}
}
#end
