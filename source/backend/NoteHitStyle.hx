package backend;

/** Timing presets keep note art independent from receptor feedback. */
class NoteHitStyle
{
 public static final styles=['Match HUD','Psych','Jasper','V-Slice','Kade','Codename','H-Slice+JS','JS Engine','Forever','FPS Plus'];
 public static function normalize(value:String):String return styles.contains(value)?value:'Match HUD';
 public static function resolve():String return ClientPrefs.data.noteHitStyle=='Match HUD'?ClientPrefs.data.hudStyle:normalize(ClientPrefs.data.noteHitStyle);
 public static function isJasper():Bool return resolve()=='Jasper';
 public static function windowMs():Float return switch(resolve()) {case 'Jasper':150;case 'Forever':180;case 'FPS Plus':160;case 'Codename','Kade','V-Slice':166.666667;default:ClientPrefs.data.safeFrames/60*1000;};
 public static function ratingWindow(name:String,original:Float):Float
 {
  var style=resolve();
  if(style=='Jasper')return switch(name){case 'sick':35;case 'good':75;case 'bad':115;default:original;};
  if(['Psych','H-Slice+JS','JS Engine'].contains(style))return original;
  return switch(name){case 'sick':45;case 'good':90;case 'bad':135;default:original;};
 }
 public static function confirmSeconds(original:Float,opponent:Bool):Float
  return resolve()=='Codename' && opponent?Math.max(original,Conductor.crochet/2000):original;
}
