package backend;

/** Encoder names and modes follow H-Slice's Game Renderer settings. */
class ChartRenderConfig
{
	public static final codecs = ['H.264','H.264 QSV','H.264 NVENC','H.264 AMF','H.265','H.265 QSV','H.265 NVENC','H.265 AMF','VP8','VP9','AV1','AV1 NVENC'];
	public static final encoders = ['libx264','h264_qsv','h264_nvenc','h264_amf','libx265','hevc_qsv','hevc_nvenc','hevc_amf','libvpx','libvpx-vp9','libsvtav1','av1_nvenc'];
	public static function fps():Int return Std.int(FlxMath.bound(ClientPrefs.data.renderFPS, 1, 1000));
	public static function encoder():String {var i=codecs.indexOf(ClientPrefs.data.renderCodec);return encoders[i<0?0:i];}
	public static function extension():String return ['VP8','VP9'].contains(ClientPrefs.data.renderCodec) ? '.webm' : '.mp4';
	public static function arguments():Array<String>
	{
		var p = ClientPrefs.data;
		var codec = encoder();
		var hardware = codec != 'libx264' && codec != 'libx265' && !codec.startsWith('lib');
		var result = ['-c:v', codec];
		if(p.renderEncodeMode == 'CRF/CQP')
		{
			var quality = Std.string(FlxMath.bound(p.renderQuality,0,51));
			result = result.concat([hardware ? (codec.endsWith('_amf') ? '-qp_i' : codec.endsWith('_nvenc') ? '-cq' : '-global_quality') : '-crf', quality]);
			if(codec == 'libvpx' || codec == 'libvpx-vp9') result = result.concat(['-b:v','0']);
		}
		else
		{
			var bitrate = Std.string(Std.int(FlxMath.bound(p.renderBitrate,.01,100)*1000000));
			result = result.concat(['-b:v',bitrate]);
			if(p.renderEncodeMode == 'CBR') result = result.concat(['-minrate',bitrate,'-maxrate',bitrate,'-bufsize',bitrate]);
		}
		return result.concat(['-pix_fmt','yuv420p']);
	}
	public static function atempo(rate:Float):String
	{
		var filters:Array<String> = [];
		while(rate > 2) {filters.push('atempo=2');rate/=2;}
		while(rate < .5 && rate > 0) {filters.push('atempo=0.5');rate*=2;}
		filters.push('atempo='+Math.max(.01,rate)); return filters.join(',');
	}
	public static function test(ffmpeg:String):String
	{
		#if sys
		try
		{
			var args=['-hide_banner','-loglevel','error','-f','lavfi','-i','color=c=black:s=64x64:r=1','-frames:v','1'];
			var process=new sys.io.Process(ffmpeg,args.concat(arguments()).concat(['-f','null','-']));
			var error=process.stderr.readAll().toString();var result=process.exitCode();process.close();
			return result==0?'':error.substr(0,1400);
		}
		catch(e:Dynamic) return Std.string(e);
		#else
		return 'Video rendering requires a desktop build.';
		#end
	}
}
