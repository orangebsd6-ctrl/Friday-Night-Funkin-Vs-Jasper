package options;

class ChartRendererSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title='Game Renderer';rpcTitle='Game Renderer Settings';
		var option=new Option('Video Framerate','Fixed simulation and output framerate. Slow rendering takes longer without dropping song frames.','renderFPS',INT);
		option.minValue=1;option.maxValue=1000;option.scrollSpeed=60;option.displayFormat='%v FPS';addOption(option);
		addOption(new Option('Video Codec','Hardware encoders require a compatible GPU and FFmpeg build. Press T in the song picker to test the selected encoder.','renderCodec',STRING,backend.ChartRenderConfig.codecs.copy()));
		addOption(new Option('Encode Mode','CRF/CQP uses a constant quality. VBR and CBR use the bitrate below.','renderEncodeMode',STRING,['CRF/CQP','VBR','CBR']));
		option=new Option('Video Bitrate','Target bitrate for VBR / CBR.','renderBitrate',FLOAT);option.minValue=.01;option.maxValue=100;option.changeValue=.25;option.scrollSpeed=3;option.decimals=2;option.displayFormat='%v Mbps';addOption(option);
		option=new Option('Video Quality','Lower values give higher quality and larger files. Used in CRF/CQP mode.','renderQuality',INT);option.minValue=0;option.maxValue=51;option.scrollSpeed=20;addOption(option);
		addOption(new Option('Unlock Framerate','Render as quickly as the computer and encoder can handle. Video timing stays fixed at Video Framerate.','renderUnlockFPS',BOOL));
		addOption(new Option('Pre Rendering','Pipe the completed frame before the next update. Off pipes it immediately after GPU drawing. Both use the same fixed recording clock.','renderPreRendering',BOOL));
		addOption(new Option('Include Countdown','Include the opening dialogue and countdown in the video, with song audio aligned to its actual start.','renderIncludeCountdown',BOOL));
		addOption(new Option('Preview Mode','Run the fixed recording clock and botplay without creating a video or requiring FFmpeg.','renderPreview',BOOL));
		option=new Option('Garbage Collection Rate','Run garbage collection after this many rendered frames. Zero disables renderer-specific collections.','renderGCRate',INT);option.minValue=0;option.maxValue=10000;option.scrollSpeed=60;addOption(option);
		addOption(new Option('Run Major Garbage Collection','Use a major collection at the renderer collection interval.','renderGCMajor',BOOL));
		addOption(new Option('Watermark','Include a small Jasper Engine watermark in exported video.','renderWatermark',BOOL));
		super();
	}
}
