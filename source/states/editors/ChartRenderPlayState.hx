package states.editors;

import states.editors.ChartRenderState.ChartRenderSession;
import backend.ChartRenderConfig;
import openfl.display.BitmapData;
import openfl.geom.Rectangle;
import openfl.geom.Matrix;
import openfl.text.TextField;
import openfl.text.TextFormat;
import sys.io.Process;

/** One simulation step per captured frame, independent of audio or wall-clock speed. */
@:access(flixel.FlxG)
@:access(flixel.sound.FlxSound)
@:access(states.PlayState)
class ChartRenderPlayState extends states.PlayState
{
 public function new(testOnly:Bool = false) {super();chartTestMode=testOnly;offlineRendering=!testOnly;}
 var capture:BitmapData;
 var captureRect:Rectangle;
 public var renderedFrames(default,null)=0;
 public var outputFile(default,null):String;
 var outputDirectory:String;
 var videoPath:String;
 var encoder:Process;
 var encoderError='';
 var finished=false;
 var pendingCapture=false;
 var awaitingDraw=false;
 var queuedPixels:haxe.io.Bytes;
 var introFrames=0;
 var previousNoteOffset:Int;
 var previousDraw:Int;
 var previousUpdate:Int;
 var previousFixed:Bool;
 var previousAutoPause:Bool;
 var previousTimeScale:Float;
 var previousVolume:Float;
 var clockInstalled=false;
 var renderWidth:Int;
 var renderHeight:Int;
 var watermark:TextField;
 var audio:Array<{path:String,offset:Float}> = [];
 var rate:Float=1;
 var elapsedFrames=0;
 var finalFramePending=false;
 var endRequested=false;
 var savedRuntime=false;
 override function create():Void
 {
  if(!chartTestMode)
  {
   previousDraw=FlxG.drawFramerate;previousUpdate=FlxG.updateFramerate;previousFixed=FlxG.fixedTimestep;
   previousNoteOffset=ClientPrefs.data.noteOffset;ClientPrefs.data.noteOffset=0;
   previousAutoPause=FlxG.autoPause;previousTimeScale=FlxG.timeScale;previousVolume=FlxG.sound.volume;savedRuntime=true;
   // Variable-timestep Flixel makes one update per draw. Override its elapsed time
   // before plugins/tweens/cameras update, so every system sees the same fixed step.
   FlxG.fixedTimestep=false;FlxG.autoPause=false;FlxG.timeScale=1;
   var drive=ClientPrefs.data.renderUnlockFPS?1000:Std.int(Math.max(30,ChartRenderConfig.fps()));
   FlxG.updateFramerate=drive;FlxG.drawFramerate=drive;FlxG.sound.volume=0;
   FlxG.signals.preUpdate.add(recordingClock);clockInstalled=true;
  }
  cpuControlled=true;super.create();
  if(chartTestMode) return;
  allowDebugKeys=false;canReset=false;canPause=false;canResync=false;practiceMode=true;
  rate=playbackRate;
  rememberAudio(inst,0);
  rememberAudio(vocals,backend.vslice.Format.number(PlayState.SONG.vslicePlayerVocalOffset));
  rememberAudio(opponentVocals,backend.vslice.Format.number(PlayState.SONG.vsliceOpponentVocalOffset));
  if(ClientPrefs.data.renderPreview) return;
  outputDirectory=Sys.getCwd()+'renders/'+ChartRenderSession.outputLabel+'-'+Std.string(Date.now().getTime())+'/';
  sys.FileSystem.createDirectory(outputDirectory);
  renderWidth=Std.int(Math.max(2,Std.int(FlxG.scaleMode.gameSize.x/2)*2));
  renderHeight=Std.int(Math.max(2,Std.int(FlxG.scaleMode.gameSize.y/2)*2));
  capture=new BitmapData(renderWidth,renderHeight,false,0xFF000000);captureRect=new Rectangle(0,0,renderWidth,renderHeight);
  if(ClientPrefs.data.renderWatermark)
  {
   watermark=new TextField();watermark.defaultTextFormat=new TextFormat('_sans',18,0xFFFFFF,true);
   watermark.text='Rendered with JASPER Engine';watermark.autoSize=LEFT;watermark.background=true;watermark.backgroundColor=0x202020;
  }
  videoPath=outputDirectory+'video-only'+ChartRenderConfig.extension();
  try
  {
   var args=['-y','-hide_banner','-loglevel','error','-f','rawvideo','-pix_fmt','argb','-video_size',renderWidth+'x'+renderHeight,
    '-framerate',Std.string(ChartRenderConfig.fps()),'-i','-','-an'];
   encoder=new Process(ChartRenderSession.ffmpeg,args.concat(ChartRenderConfig.arguments()).concat([videoPath]));
   var running=encoder;
   // Drain stderr concurrently: a full OS pipe must never stall frame writes.
   sys.thread.Thread.create(function(){try {while(true){var line=running.stderr.readLine();encoderError=(encoderError+'\n'+line).substr(-8192);}}catch(e:Dynamic){}});
   FlxG.stage.window.onRender.add(captureFrame,false,-1000);
  }
  catch(e:Dynamic){fail('Could not start FFmpeg: '+Std.string(e));}
 }
 function rememberAudio(sound:FlxSound, offset:Float):Void
 {
  if(sound==null || sound._sound==null) return;
  for(path=>cached in Paths.currentTrackedSounds) if(cached==sound._sound && sys.FileSystem.exists(path))
  {
   for(item in audio) if(item.path==path && item.offset==offset) return;
   audio.push({path:path,offset:offset});return;
  }
 }
 function recordingClock():Void
 {
  if(finished)return;
  if(queuedPixels!=null) {try {pipePixels(queuedPixels);}catch(e:Dynamic){fail(Std.string(e));return;}queuedPixels=null;}
  FlxG.elapsed=awaitingDraw?0:1/ChartRenderConfig.fps();
  awaitingDraw=true;
 }
 override function startSong():Void
 {
  if(offlineRendering)introFrames=renderedFrames+(queuedPixels!=null?1:0);
  super.startSong();
  if(!offlineRendering) return;
  FlxG.sound.music.onComplete=null;FlxG.sound.music.pause();vocals.pause();opponentVocals.pause();
  Conductor.songPosition=Conductor.offset;
 }
 override function update(elapsed:Float):Void
 {
  if(chartTestMode){super.update(elapsed);return;}
  if(finished) return;
  if(FlxG.keys.justPressed.ESCAPE){finishRender();MusicBeatState.switchState(new ChartRenderState());return;}
  if(pendingCapture || elapsed<=0) return;
  if(finalFramePending){endRequested=true;finishSong(true);finalFramePending=false;if(transitioning)return;}
  super.update(elapsed);
  if(!startingSong && !paused)
  {
   if(FlxG.sound.music!=null) FlxG.sound.music.pause();vocals.pause();opponentVocals.pause();
   if(!endRequested && (Conductor.songPosition-Conductor.offset)>=songLength) finalFramePending=true;
  }
 }
 override function draw():Void
 {
  super.draw();
  if(chartTestMode || finished) return;
  if((startingSong && !ClientPrefs.data.renderIncludeCountdown) || paused || finalFramePending){awaitingDraw=false;return;}
  if(ClientPrefs.data.renderPreview) {renderedFrames++;collect();awaitingDraw=false;return;}
  pendingCapture=true;
 }
 function collect():Void
 {
  var every=ClientPrefs.data.renderGCRate;
  if(every>0 && renderedFrames%every==0) cpp.vm.Gc.run(ClientPrefs.data.renderGCMajor);
 }
 function captureFrame(context:lime.graphics.RenderContext):Void
 {
  if(!pendingCapture || finished || encoder==null) return;
  try
  {
   var image=FlxG.stage.window.readPixels();if(image==null)throw 'The window did not provide a rendered frame.';
   var screen=BitmapData.fromImage(image);
   var rx=image.width/FlxG.stage.window.width,ry=image.height/FlxG.stage.window.height;
   var sx=renderWidth/(FlxG.scaleMode.gameSize.x*rx),sy=renderHeight/(FlxG.scaleMode.gameSize.y*ry);
   capture.fillRect(captureRect,0xFF000000);
   capture.draw(screen,new Matrix(sx,0,0,sy,-FlxG.scaleMode.offset.x*rx*sx,-FlxG.scaleMode.offset.y*ry*sy));screen.dispose();
   if(watermark!=null)capture.draw(watermark,new Matrix(1,0,0,1,Math.max(0,renderWidth-watermark.width-12),Math.max(0,renderHeight-watermark.height-12)));
   var pixels=capture.getPixels(captureRect);
   if(ClientPrefs.data.renderPreRendering){queuedPixels=pixels;pendingCapture=false;}else pipePixels(pixels);
  }
  catch(e:Dynamic){fail('Frame capture failed: '+Std.string(e));}
 }
 function pipePixels(pixels:haxe.io.Bytes):Void
 {
  encoder.stdin.writeBytes(pixels,0,pixels.length);renderedFrames++;collect();pendingCapture=false;awaitingDraw=false;
 }
 function fail(message:String):Void
 {
  ChartRenderSession.error=message+'\n'+encoderError;finished=true;pendingCapture=false;
  if(encoder!=null){try{encoder.stdin.close();encoder.kill();encoder.close();}catch(e:Dynamic){}encoder=null;}
  restoreRuntime();MusicBeatState.switchState(new ChartRenderState());
 }
 override public function returnToChartTest():Void
 {
  if(chartTestMode){super.returnToChartTest();return;}
  finishRender();transitioning=true;MusicBeatState.switchState(new ChartRenderState());
 }
 function finishRender():Void
 {
  if(finished)return;finished=true;pendingCapture=false;
  try
  {
   if(encoder!=null)
   {
    if(queuedPixels!=null){pipePixels(queuedPixels);queuedPixels=null;}
    encoder.stdin.close();var code=encoder.exitCode();encoder.close();encoder=null;
    if(code!=0)throw 'Video encoder failed ('+code+'): '+encoderError;
    var args=['-y','-hide_banner','-loglevel','error','-i',videoPath];
    var filters:Array<String>=[];var labels:Array<String>=[];
    for(i=>item in audio)
    {
     args=args.concat(['-i',item.path]);var chain='['+(i+1)+':a]';
     if(item.offset<0)chain+='atrim=start='+(-item.offset/1000)+',asetpts=PTS-STARTPTS,';
     var delay=Math.max(0,item.offset)+introFrames/ChartRenderConfig.fps()*1000*rate;
     if(delay>0)chain+='adelay='+Math.round(delay)+':all=1,';
     chain+=ChartRenderConfig.atempo(rate)+'[a'+i+']';filters.push(chain);labels.push('[a'+i+']');
    }
    if(audio.length>0)
    {
     filters.push(labels.join('')+'amix=inputs='+audio.length+':normalize=0:duration=longest,apad[mix]');
     args=args.concat(['-filter_complex',filters.join(';'),'-map','0:v:0','-map','[mix]','-c:a',ChartRenderConfig.extension()=='.webm'?'libopus':'aac','-shortest']);
    }
    else args=args.concat(['-map','0:v:0','-an']);
    outputFile=outputDirectory+ChartRenderSession.outputLabel+ChartRenderConfig.extension();
    var muxer=new Process(ChartRenderSession.ffmpeg,args.concat(['-c:v','copy',outputFile]));
    var error=muxer.stderr.readAll().toString();var code=muxer.exitCode();muxer.close();
    if(code!=0)throw 'Audio mux failed: '+error;
    sys.FileSystem.deleteFile(videoPath);
    ChartRenderSession.error='Saved '+outputFile;
   }
   else if(ClientPrefs.data.renderPreview)ChartRenderSession.error='Preview complete. No video was written.';
  }
  catch(e:Dynamic){ChartRenderSession.error=Std.string(e);trace(ChartRenderSession.error);}
  restoreRuntime();
 }
 function restoreRuntime():Void
 {
  if(clockInstalled){FlxG.signals.preUpdate.remove(recordingClock);clockInstalled=false;}
  if(!savedRuntime)return;savedRuntime=false;
  ClientPrefs.data.noteOffset=previousNoteOffset;
  FlxG.fixedTimestep=previousFixed;FlxG.autoPause=previousAutoPause;FlxG.timeScale=previousTimeScale;
  FlxG.updateFramerate=previousUpdate;FlxG.drawFramerate=previousDraw;FlxG.sound.volume=previousVolume;
 }
 override function destroy():Void
 {
  if(!chartTestMode)
  {
   FlxG.stage.window.onRender.remove(captureFrame);
   if(!finished)finishRender();restoreRuntime();
   if(capture!=null){capture.dispose();capture=null;}
   audio=[];watermark=null;queuedPixels=null;
  }
  super.destroy();
 }
}
