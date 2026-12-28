package cutscenes;
import cutscenes.DialogueBoxPsych.DialogueFile;
/** Adapter for the original Week 6 :speaker:text format. */
class DialogueBox extends DialogueBoxPsych
{
 public function new(talkingRight:Bool=true,?dialogueList:Array<String>) super(fromLegacy(dialogueList));
 public static function fromLegacy(values:Array<String>):DialogueFile
 {
  var result:DialogueFile={dialogue:[]};
  if(values!=null)for(value in values){
   if(value==null||value.trim()=='')continue;var parts=value.split(':');
   if(parts.length>=3&&parts[0]==''){parts.shift();var speaker=parts.shift();result.dialogue.push({speaker:speaker=='bf'?'bf':'dad',name:speaker=='bf'?'Boyfriend':speaker,text:parts.join(':')});}
   else result.dialogue.push({speaker:'dad',text:value});
  }
  return result;
 }
}
