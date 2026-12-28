package cutscenes;

import backend.Song;
import cutscenes.DialogueBoxPsych.DialogueFile;

/** Original Jasper conversations around the base game's existing story events. */
class BaseGameDialogue
{
 public static final songs = ['tutorial','bopeebo','fresh','dad-battle','spookeez','south','monster',
  'pico','philly-nice','blammed','satin-panties','high','milf','cocoa','eggnog','winter-horrorland',
  'senpai','roses','thorns','ugh','guns','stress','darnell','lit-up','2hot','blazin'];

 public static function songId(song:String):String
 {
  return switch(Paths.formatToSongPath(song)) {case 'dadbattle':'dad-battle';case 'philly':'philly-nice';default:Paths.formatToSongPath(song);};
 }

 public static function isBaseSong():Bool
 {
  if(PlayState.SONG == null || Mods.currentModDirectory != '' || PlayState.SONG.vsliceTimeChanges != null) return false;
  var song = songId(PlayState.SONG.song);
  if(!songs.contains(song) || Song.chartPath == null) return false;
  // A global mod can replace a stock-named chart without changing currentModDirectory.
  var origin = Song.chartPath.split('\\').join('/');
  var marker = origin.indexOf('/data/');
  return origin.startsWith('assets/') && marker >= 0 && songId(origin.substr(marker + 6).split('/')[0]) == song;
 }

 public static function shouldPlay(state:PlayState):Bool
 {
  return isBaseSong() && PlayState.SONG.song.toLowerCase() != 'tutorial' && PlayState.isStoryMode
   && !PlayState.seenCutscene && !PlayState.chartingMode && !state.chartTestMode && PlayState.startOnTime <= 0
   && !state.endingSong && !Std.isOfType(state,states.editors.ChartRenderPlayState);
 }

 public static function load(song:String):DialogueFile
 {
  song = songId(song);
  if(!songs.contains(song)) return {dialogue:[]};
  // Explicit base path: never resolve these conversations through a mod or global mod.
  return DialogueBoxPsych.parseDialogue(Paths.getSharedPath('data/' + song + '/' + (song == 'tutorial' ? 'dialogue' : 'jasper-dialogue') + '.json'));
 }
}
