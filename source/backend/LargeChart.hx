package backend;

import objects.Note;
import haxe.ds.ArraySort;

/** Compile large charts without constructing one FlxSprite per future note. */
class LargeChart
{
 public static inline var THRESHOLD:Int = 20000;
 public static inline var MAX_ACTIVE:Int = 4096;
 public static inline var SPAWNS_PER_FRAME:Int = 512;
 public static function needed(song:Song.SwagSong):Bool
 {
  if(song.jasperStreamNotes == true || song.jasperNoteRuns != null) return true;
  var count:Float = 0;
  var bpm = validBpm(song.bpm);
  for(section in song.notes)
  {
   if(section == null || section.sectionNotes == null) continue;
   if(section.changeBPM == true) bpm = validBpm(section.bpm);
   for(row in section.sectionNotes)
   {
    if(row == null || row.length < 3) continue;
    count++;
    var hold:Float = row[2];
    if(Math.isFinite(hold) && hold > 0) count += Math.ffloor(hold / (15000 / bpm) + 0.5);
    if(count >= THRESHOLD) return true;
   }
  }
  return false;
 }
 static function validBpm(bpm:Float):Float
 {
  if(!Math.isFinite(bpm) || bpm <= 0) throw new haxe.Exception('Chart BPM must be finite and greater than zero.');
  return bpm;
 }
 public static function noteType(value:Dynamic):String
 {
  if(Std.isOfType(value,String)) return cast value;
  if(value == null || (!Std.isOfType(value,Int) && !Std.isOfType(value,Float))) return '';
  var index:Float = cast value;
  return Math.isFinite(index) && index == Math.floor(index) && index >= 0 && index < Note.defaultNoteTypes.length ? Note.defaultNoteTypes[Std.int(index)] : '';
 }
 public static function build(song:Song.SwagSong,columns:Int):{notes:Array<ChartNote>,types:Array<String>,duplicates:Int}
 {
  var heads:Array<ChartNote> = [];
  var bpm = validBpm(song.bpm);
  var types:Array<String> = [];
  for(section in song.notes)
  {
   if(section == null || section.sectionNotes == null) continue;
   if(section.changeBPM == true) bpm = validBpm(section.bpm);
   for(raw in section.sectionNotes)
   {
    var row:Array<Dynamic> = cast raw;
    if(row == null || row.length < 3) continue;
    var time:Float = row[0]; var lane:Float = row[1]; var hold:Float = row[2];
    if(!Math.isFinite(time) || !Math.isFinite(lane) || lane != Math.floor(lane) || lane < 0 || lane >= columns*2) continue;
    var type:String = noteType(row[3]);
    if(type == null) type = '';
    var note = new ChartNote(time + ClientPrefs.data.noteOffset, Std.int(lane % columns), lane < columns);
    note.sustainLength = Math.isFinite(hold) ? Math.max(0,hold) : 0;
    note.noteType = type;
    note.gfNote = type == 'GF Sing' || section.gfSection == true && note.mustPress == section.mustHitSection;
    note.animSuffix = type == 'Alt Animation' || section.altAnim == true && !note.mustPress ? '-alt' : '';
    note.vsliceParams = Std.isOfType(row[4],Array) ? cast row[4] : null;
    note.stepCrochet = 15000 / bpm;
    heads.push(note);
    if(!types.contains(type)) types.push(type);
   }
  }
  ArraySort.sort(heads,PlayState.sortByTime);
  // A last-head lookup per side/lane/type avoids scanning an entire dense time bucket.
  var last:Array<Map<String,ChartNote>> = [for(i in 0...columns*2) new Map()];
  var duplicates = 0;
  for(note in heads)
  {
   var lane = note.noteData + (note.mustPress ? 0 : columns);
   var previous = last[lane].get(note.noteType);
   if(previous != null && Math.abs(note.strumTime-previous.strumTime) < FlxMath.EPSILON)
   {previous.discarded=true;duplicates++;}
   last[lane].set(note.noteType,note);
  }
  var notes:Array<ChartNote> = [];
  for(head in heads)
  {
   if(head.discarded) continue;
   notes.push(head);
   var expanded = Math.ffloor(head.sustainLength / head.stepCrochet + 0.5);
   if(!Math.isFinite(expanded) || expanded < 0 || expanded > 1000000) throw new haxe.Exception('Sustain is too long to load safely at ' + head.strumTime + ' ms.');
   var segments = Std.int(expanded);
   head.tailCount = head.remainingTails = segments;
   for(i in 0...segments)
   {
    var tail = new ChartNote(head.strumTime+head.stepCrochet*i,head.noteData,head.mustPress);
    tail.parent=head;tail.isSustainNote=true;tail.isSustainEnd=i==segments-1;
    tail.noteType=head.noteType;tail.gfNote=head.gfNote;tail.animSuffix=head.animSuffix;
    tail.vsliceParams=head.vsliceParams;tail.stepCrochet=head.stepCrochet;
    notes.push(tail);
   }
  }
  for(batch in DenseNoteRuns.batches(DenseNoteRuns.read(song.jasperNoteRuns,columns)))
  {
   var data = new ChartNote(batch.last + ClientPrefs.data.noteOffset,batch.lane % columns,batch.lane < columns);
   data.density = batch.count;
   data.firstTime = batch.first + ClientPrefs.data.noteOffset;
   data.stepCrochet = 15000 / validBpm(song.bpm);
   notes.push(data);
  }
  ArraySort.sort(notes,PlayState.sortByTime);
  return {notes:notes,types:types,duplicates:duplicates};
 }
}
