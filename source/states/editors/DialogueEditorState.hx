package states.editors;

import cutscenes.DialogueBoxPsych;
import objects.Character;
import openfl.net.FileReference;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.net.FileFilter;
import states.editors.content.Prompt;

/** Edits the same speech-bubble data and renderer used during gameplay. */
class DialogueEditorState extends MusicBeatState implements PsychUIEventHandler.PsychUIEvent
{
 var dialogueFile:DialogueFile={dialogue:[{speaker:'gf',text:'Hey! Ready to make some noise?',speed:.035}]};
 var selected=0;
 var editorCamera:backend.ui.HudCamera;
 var preview:DialogueBoxPsych;
 var leftActor:Character;
 var rightActor:Character;
 var speaker:PsychUIInputText;
 var display:PsychUIInputText;
 var expression:PsychUIInputText;
 var content:PsychUIInputText;
 var sound:PsychUIInputText;
 var speed:PsychUINumericStepper;
 var angry:PsychUICheckBox;
 var status:FlxText;
 var dirty=false;
 var refreshing=false;
 var playing=false;
 var file:FileReference;
 override public function create():Void
 {
  super.create();persistentUpdate=persistentDraw=true;FlxG.mouse.visible=true;editorCamera=new backend.ui.HudCamera();FlxG.cameras.reset(editorCamera);add(new backend.ui.FunkinMenuBackdrop('Speech Bubble Editor',0xFF9271FD,1280,720));
  leftActor=new Character(580,280,'gf');leftActor.scale.set(.6,.6);leftActor.updateHitbox();add(leftActor);
  rightActor=new Character(960,370,'bf',true);rightActor.scale.set(.6,.6);rightActor.updateHitbox();add(rightActor);
  var panel=new FlxSprite(12,108).makeGraphic(420,410,0xEE141421);add(panel);
  
  caption(24,120,'Speaker / stage role',14);
  speaker=input(24,142,180,'gf');display=input(224,142,190,'');caption(224,120,'Display name',12);
  caption(24,178,'Animation (optional)',14);expression=input(24,200,180,'');
  caption(224,178,'Seconds / character',14);speed=new PsychUINumericStepper(224,200,.005,.035,0,.5,3);add(speed);
  angry=new PsychUICheckBox(24,244,'Emphasized bubble',200);add(angry);
  caption(24,278,'Text sound (none disables)',14);sound=input(24,300,390,'dialogue');
  caption(24,338,'Text (Shift+Enter inserts a line break)',14);content=input(24,360,390,'');
  content.onPressEnter=function(e){if(e.shiftKey){content.text+='\n';content.caretIndex=content.text.length;}else PsychUIInputText.focusOn=null;};
  button(24,406,'Previous',function(){select(-1);});button(124,406,'Next',function(){select(1);});
  button(224,406,'Add line',addLine);button(324,406,'Delete line',deleteLine);
  button(24,450,'Load JSON',load);button(124,450,'Save JSON',save);
  button(224,450,'Play scene',playScene);button(324,450,'Replay line',function(){showLine();});
  status=new FlxText(20,540,400,'',16);status.setFormat(Paths.font('hslice-vcr.ttf'),16,FlxColor.WHITE);add(status);
  caption(20,620,'A / D: choose line\nSPACE: replay    ESC: return\nNo dialogue portraits or bubble atlas required.',16);
  refreshing=true;select(0);refreshing=false;
 }
 function caption(x:Float,y:Float,text:String,size:Int):Void {var t=new FlxText(x,y,405,text,size);t.setFormat(Paths.font('hslice-vcr.ttf'),size,FlxColor.WHITE);add(t);}
 function input(x:Float,y:Float,w:Int,value:String):PsychUIInputText {var t=new PsychUIInputText(x,y,w,value,16);add(t);return t;}
 function button(x:Float,y:Float,name:String,action:Void->Void):Void {add(backend.ui.FunkinMenuBackdrop.button(x,y,name,action,94,28));}
 function persist():Void
 {
  if(refreshing||content==null)return;
  dialogueFile.dialogue[selected]={speaker:speaker.text,name:display.text,expression:expression.text,text:content.text,speed:speed.value,sound:sound.text,boxState:angry.checked?'angry':'normal'};
 }
 function select(delta:Int):Void
 {
  persist();selected=FlxMath.wrap(selected+delta,0,dialogueFile.dialogue.length-1);
  var line=DialogueBoxPsych.normalize({dialogue:[dialogueFile.dialogue[selected]]}).dialogue[0];
  refreshing=true;speaker.text=line.speaker;display.text=line.name;expression.text=line.expression;content.text=line.text;
  speed.value=line.speed;sound.text=line.sound;angry.checked=line.boxState=='angry';refreshing=false;
  status.text='Line '+(selected+1)+' / '+dialogueFile.dialogue.length+(dirty?' - unsaved':'');showLine();
 }
 function makePreview(data:DialogueFile):Void
 {
  if(preview!=null){remove(preview);preview.finishThing=null;preview.destroy();}
  preview=new DialogueBoxPsych(data);preview.acceptInput=playing;
  preview.anchorProvider=function(who,p){p.set(who=='bf'||who=='boyfriend'||who=='player'?1090:730,310);};
  add(preview);
 }
 function showLine():Void {persist();playing=false;makePreview({dialogue:[dialogueFile.dialogue[selected]]});}
 function playScene():Void
 {
  persist();PsychUIInputText.focusOn=null;playing=true;makePreview(dialogueFile);
  preview.finishThing=function(){var old=preview;preview=null;remove(old);playing=false;};
 }
 function addLine():Void {persist();dialogueFile.dialogue.insert(selected+1,{speaker:'bf',text:'New line.',speed:.035});dirty=true;select(1);}
 function deleteLine():Void
 {
  if(dialogueFile.dialogue.length<=1){status.text='Keep at least one dialogue line.';return;}
  dialogueFile.dialogue.splice(selected,1);selected=Std.int(Math.min(selected,dialogueFile.dialogue.length-1));dirty=true;
  refreshing=true;select(0);refreshing=false;
 }
 public function UIEvent(id:String,sender:Dynamic):Void
 {
  if(refreshing)return;
  if(id==PsychUIInputText.CHANGE_EVENT||id==PsychUINumericStepper.CHANGE_EVENT||id==PsychUICheckBox.CLICK_EVENT)
  {persist();dirty=true;status.text='Line '+(selected+1)+' / '+dialogueFile.dialogue.length+' - unsaved';showLine();}
 }
 override public function update(elapsed:Float):Void
 {
  ClientPrefs.toggleVolumeKeys(PsychUIInputText.focusOn==null);
  if(!playing&&PsychUIInputText.focusOn==null)
  {
   if(FlxG.keys.justPressed.A)select(-1);if(FlxG.keys.justPressed.D)select(1);if(FlxG.keys.justPressed.SPACE)showLine();
   if(FlxG.keys.justPressed.ESCAPE)
   {
    if(dirty)openSubState(new ExitConfirmationPrompt());
    else MusicBeatState.switchState(new MasterEditorMenu());
   }
  }
  super.update(elapsed);
 }
 function load():Void
 {
  if(file!=null)return;file=new FileReference();file.addEventListener(Event.SELECT,onSelected);
  file.addEventListener(Event.COMPLETE,onRead);file.addEventListener(Event.CANCEL,onCancel);file.addEventListener(IOErrorEvent.IO_ERROR,onError);
  file.browse([new FileFilter('Dialogue JSON','*.json')]);
 }
 function onSelected(_):Void {file.load();}
 function onRead(_):Void
 {
  try {
   var parsed=DialogueBoxPsych.parseText(file.data.toString());
   if(parsed.dialogue.length==0)throw 'No valid dialogue lines.';
   dialogueFile=parsed;selected=0;dirty=false;refreshing=true;select(0);refreshing=false;
  }catch(error:Dynamic){status.text='Could not load dialogue: '+Std.string(error);}
  clearFile();
 }
 function save():Void
 {
  if(file!=null)return;persist();file=new FileReference();file.addEventListener(Event.COMPLETE,onSaved);
  file.addEventListener(Event.CANCEL,onCancel);file.addEventListener(IOErrorEvent.IO_ERROR,onError);
  file.save(haxe.Json.stringify(DialogueBoxPsych.normalize(dialogueFile),'\t'),'dialogue.json');
 }
 function onSaved(_):Void {dirty=false;status.text='Saved dialogue.json';clearFile();}
 function onCancel(_):Void {clearFile();}
 function onError(_):Void {status.text='File operation failed.';clearFile();}
 function clearFile():Void
 {
  if(file==null)return;
  file.removeEventListener(Event.SELECT,onSelected);file.removeEventListener(Event.COMPLETE,onRead);file.removeEventListener(Event.COMPLETE,onSaved);
  file.removeEventListener(Event.CANCEL,onCancel);file.removeEventListener(IOErrorEvent.IO_ERROR,onError);file=null;
 }
 override public function onResize(width:Int,height:Int):Void
 {
  super.onResize(width,height);
  if(editorCamera!=null){editorCamera.setSize(FlxG.initialWidth,FlxG.initialHeight);editorCamera.refreshViewport(true);}
 }
 override public function destroy():Void {clearFile();ClientPrefs.toggleVolumeKeys(true);super.destroy();}
}
