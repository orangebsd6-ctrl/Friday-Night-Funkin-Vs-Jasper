package backend;

import objects.Note;

/** Pending data for large charts. Graphics and animation controllers exist only after spawning. */
@:keep
class ChartNote
{
 public var strumTime:Float;
 public var density:Int = 1;
 public var firstTime:Float = 0;
 public var noteData:Int;
 public var mustPress:Bool;
 public var sustainLength:Float = 0;
 public var isSustainNote:Bool = false;
 public var noteType:String = '';
 public var animSuffix:String = '';
 public var gfNote:Bool = false;
 public var vsliceParams:Array<Dynamic>;
 public var parent:ChartNote;
 public var stepCrochet:Float = 0;
 public var tailCount:Int = 0;
 public var remainingTails:Int = 0;
 public var headHeight:Float = 0;
 public var isSustainEnd:Bool = false;
 public var discarded:Bool = false;
 public var wasGoodHit:Bool = false;
 public var missed:Bool = false;
 public var live:Note;
 var changes:Dynamic;
 var splashData:objects.Note.NoteSplashData;
 var splashDefaults:Dynamic;
 var customData:Map<String,Dynamic>;

 public function new(time:Float, lane:Int, player:Bool)
 {
  strumTime = time; noteData = lane; mustPress = player;
 }
 function read(name:String, fallback:Dynamic):Dynamic
  return changes != null && Reflect.hasField(changes,name) ? Reflect.field(changes,name) : fallback;
 function write(name:String, value:Dynamic):Dynamic
 {
  if(changes == null) changes = {};
  Reflect.setField(changes,name,value);
  return value;
 }
 public var keyCount(get,never):Int;
 function get_keyCount():Int return MultiKey.count(PlayState.SONG);
 public var singData(get,never):Int;
 function get_singData():Int return MultiKey.singDirection(noteData,keyCount);
 public var noteColor(get,never):String;
 function get_noteColor():String return Note.colArray[singData];
 public var extraData(get,never):Map<String,Dynamic>;
 function get_extraData():Map<String,Dynamic> {if(customData == null) customData = []; return customData;}
 public var noteSplashData(get,set):objects.Note.NoteSplashData;
 function get_noteSplashData():objects.Note.NoteSplashData
 {
  if(splashData == null)
  {
   splashData = {disabled:false,texture:PlayState.SONG.splashSkin,useGlobalShader:false,
    useRGBShader:PlayState.SONG.disableNoteRGB != true,antialiasing:!PlayState.isPixelStage,r:-1,g:-1,b:-1,a:ClientPrefs.data.splashAlpha};
   if(noteType == 'Hurt Note') {splashData.texture='noteSplashes/noteSplashes-electric';splashData.r=0xFFFF0000;splashData.g=0xFF101010;}
   splashDefaults=Reflect.copy(splashData);
  }
  return splashData;
 }
 function set_noteSplashData(value:objects.Note.NoteSplashData):objects.Note.NoteSplashData {splashDefaults=null;return splashData=value;}
 public var multSpeed(get,set):Float;
 function get_multSpeed():Float return cast read('multSpeed', 1);
 function set_multSpeed(value:Float):Float return cast write('multSpeed', value);
 public var multAlpha(get,set):Float;
 function get_multAlpha():Float return cast read('multAlpha', isSustainNote ? 0.6 : 1);
 function set_multAlpha(value:Float):Float return cast write('multAlpha', value);
 public var offsetX(get,set):Float;
 function get_offsetX():Float return cast read('offsetX', 0);
 function set_offsetX(value:Float):Float return cast write('offsetX', value);
 public var offsetY(get,set):Float;
 function get_offsetY():Float return cast read('offsetY', 0);
 function set_offsetY(value:Float):Float return cast write('offsetY', value);
 public var offsetAngle(get,set):Float;
 function get_offsetAngle():Float return cast read('offsetAngle', 0);
 function set_offsetAngle(value:Float):Float return cast write('offsetAngle', value);
 public var copyX(get,set):Bool;
 function get_copyX():Bool return cast read('copyX', true);
 function set_copyX(value:Bool):Bool return cast write('copyX', value);
 public var copyY(get,set):Bool;
 function get_copyY():Bool return cast read('copyY', true);
 function set_copyY(value:Bool):Bool return cast write('copyY', value);
 public var copyAngle(get,set):Bool;
 function get_copyAngle():Bool return cast read('copyAngle', !isSustainNote);
 function set_copyAngle(value:Bool):Bool return cast write('copyAngle', value);
 public var copyAlpha(get,set):Bool;
 function get_copyAlpha():Bool return cast read('copyAlpha', true);
 function set_copyAlpha(value:Bool):Bool return cast write('copyAlpha', value);
 public var blockHit(get,set):Bool;
 function get_blockHit():Bool return cast read('blockHit', false);
 function set_blockHit(value:Bool):Bool return cast write('blockHit', value);
 public var ignoreNote(get,set):Bool;
 function get_ignoreNote():Bool return cast read('ignoreNote', noteType == 'Hurt Note' && mustPress);
 function set_ignoreNote(value:Bool):Bool return cast write('ignoreNote', value);
 public var noAnimation(get,set):Bool;
 function get_noAnimation():Bool return cast read('noAnimation', noteType == 'No Animation' || noteType == 'noanim' || noteType == 'qt-go-go-go-note');
 function set_noAnimation(value:Bool):Bool return cast write('noAnimation', value);
 public var noMissAnimation(get,set):Bool;
 function get_noMissAnimation():Bool return cast read('noMissAnimation', noteType == 'No Animation' || noteType == 'noanim' || noteType == 'qt-go-go-go-note');
 function set_noMissAnimation(value:Bool):Bool return cast write('noMissAnimation', value);
 public var ratingDisabled(get,set):Bool;
 function get_ratingDisabled():Bool return cast read('ratingDisabled', false);
 function set_ratingDisabled(value:Bool):Bool return cast write('ratingDisabled', value);
 public var hitHealth(get,set):Float;
 function get_hitHealth():Float return cast read('hitHealth', 0.02);
 function set_hitHealth(value:Float):Float return cast write('hitHealth', value);
 public var missHealth(get,set):Float;
 function get_missHealth():Float return cast read('missHealth', noteType == 'Hurt Note' ? (isSustainNote ? 0.25 : 0.1) : 0.1);
 function set_missHealth(value:Float):Float return cast write('missHealth', value);
 public var texture(get,set):String;
 function get_texture():String return cast read('texture', '');
 function set_texture(value:String):String return cast write('texture', value);
 public var hitsoundDisabled(get,set):Bool;
 function get_hitsoundDisabled():Bool return cast read('hitsoundDisabled', isSustainNote);
 function set_hitsoundDisabled(value:Bool):Bool return cast write('hitsoundDisabled', value);
 public var hitsound(get,set):String;
 function get_hitsound():String return cast read('hitsound', 'hitsound');
 function set_hitsound(value:String):String return cast write('hitsound', value);
 public var visible(get,set):Bool;
 function get_visible():Bool return cast read('visible', true);
 function set_visible(value:Bool):Bool return cast write('visible', value);
 public var active(get,set):Bool;
 function get_active():Bool return cast read('active', true);
 function set_active(value:Bool):Bool return cast write('active', value);
 public var alpha(get,set):Float;
 function get_alpha():Float return cast read('alpha', isSustainNote ? 0.6 : 1);
 function set_alpha(value:Float):Float return cast write('alpha', value);
 public var earlyHitMult(get,set):Float;
 function get_earlyHitMult():Float return cast read('earlyHitMult', isSustainNote ? 0 : 1);
 function set_earlyHitMult(value:Float):Float return cast write('earlyHitMult', value);
 public var lateHitMult(get,set):Float;
 function get_lateHitMult():Float return cast read('lateHitMult', 1);
 function set_lateHitMult(value:Float):Float return cast write('lateHitMult', value);
 public var lowPriority(get,set):Bool;
 function get_lowPriority():Bool return cast read('lowPriority', noteType == 'Hurt Note');
 function set_lowPriority(value:Bool):Bool return cast write('lowPriority', value);
 public var hitCausesMiss(get,set):Bool;
 function get_hitCausesMiss():Bool return cast read('hitCausesMiss', noteType == 'Hurt Note');
 function set_hitCausesMiss(value:Bool):Bool return cast write('hitCausesMiss', value);

 // Future sustains derive their size from the current speed when they spawn.
 public function resizeByRatio(ratio:Float):Void {}
 public function kill():Void {active=false;visible=false;ignoreNote=true;}
 public function destroy():Void {discarded=true;}

 public function canBatch():Bool
  return noteType == '' && !isSustainNote && sustainLength == 0 && changes == null && splashData == null && customData == null && vsliceParams == null;
 public function matchesBatch(other:ChartNote):Bool
  return other != null && other.canBatch() && noteData == other.noteData && mustPress == other.mustPress && gfNote == other.gfNote && animSuffix == other.animSuffix;

 public function materialize(game:PlayState, recycled:Note = null):Note
 {
  var head:Note = null;
  if(parent != null)
  {
   if(parent.live == null) parent.live = parent.materialize(game);
   head = parent.live;
  }
  // Use the head rather than a destroyed predecessor: long holds cross spawn windows.
  var note = recycled;
  if(note == null) note = new Note(strumTime - ClientPrefs.data.noteOffset, noteData, head, isSustainNote, false, game, keyCount);
  else
  {
   // Only untouched ordinary heads without scripts enter this pool.
   note.revive();note.active=true;note.visible=true;note.alpha=1;
   note.strumTime=strumTime;note.canBeHit=false;note.tooLate=false;
   note.wasGoodHit=false;note.missed=false;note.ignoreNote=false;note.hitByOpponent=false;note.noteWasHit=false;
   note.chartDensity=1;note.chartBatch=null;note.spawned=false;
   note.prevNote=note;note.nextNote=null;
   note.animation.play(note.noteColor+'Scroll',true);
  }
  note.chartData = this;
  note.chartReleased = false;
  note.chartDensity = density;
  note.mustPress = mustPress; note.sustainLength = sustainLength;
  note.gfNote = gfNote; note.animSuffix = animSuffix; note.noteType = noteType;
  note.vsliceParams = vsliceParams; note.scrollFactor.set();
  note.parent = head;
  if(isSustainNote)
  {
   if(!isSustainEnd)
   {
    note.animation.play(note.noteColor + 'hold');
    note.scale.y *= stepCrochet / 100 * 1.05 * game.songSpeed / game.playbackRate;
    if(PlayState.isPixelStage) note.scale.y *= 1.19 * (6 * PlayState.daPixelZoom / note.height);
    else note.scale.y *= Note.SUSTAIN_SIZE / note.frameHeight;
    note.updateHitbox();
   }
   note.correctionOffset = !PlayState.isPixelStage && ClientPrefs.data.downScroll ? 0 : parent.headHeight / 2;
   head.tail.push(note);
   if(head.missed || parent.missed) {note.missed=true;note.ignoreNote=true;note.tooLate=true;note.alpha=0.35;}
  }
  var position = ArrowLayout.position(ClientPrefs.data.arrowLayout,mustPress?1:0,noteData,
   FlxG.initialWidth,FlxG.initialHeight,ClientPrefs.data.downScroll,ClientPrefs.data.middleScroll,keyCount);
  note.x = position.x + note.offsetX;
  if(changes != null) for(field in Reflect.fields(changes)) Reflect.setProperty(note,field,Reflect.field(changes,field));
  if(splashData != null) for(field in Reflect.fields(splashData))
   if(splashDefaults == null || Reflect.field(splashData,field) != Reflect.field(splashDefaults,field))
    Reflect.setField(note.noteSplashData,field,Reflect.field(splashData,field));
  if(customData != null) note.extraData = customData;
  if(tailCount > 0) {live = note;headHeight = note.height;}
  return note;
 }
}
