package options;

import backend.WindowResolution;

class ResolutionSubState extends MusicBeatSubstate
{
	var widthInput:PsychUIInputText;
	var heightInput:PsychUIInputText;
	var status:FlxText;
	var previousMouse:Bool;
	var ready:Bool = false;
	var fields:Array<PsychUIInputText>;
	static final presets = ['Custom', '854 x 480', '1024 x 768', '1280 x 720', '1600 x 900', '1920 x 1080', '2560 x 1440', '3440 x 1440', '3840 x 2160'];

	public function new()
	{
		super();
		previousMouse = FlxG.mouse.visible;
		FlxG.mouse.visible = true;
		ClientPrefs.toggleVolumeKeys(false);
		add(new backend.ui.FunkinMenuBackdrop('Resolution',0xFFEA71FD));
		add(new FlxSprite(110,112).makeGraphic(960,510,0xAA000000));
		label(150, 145, 'Choose a preset or type a custom width and height in pixels.', 20);
		label(150, 183, 'Free Resolution expands the view. Fullscreen uses your display size.', 17);
		label(150, 250, 'Presets', 20);
		var picker = new PsychUIDropDownMenu(150, 283, presets, function(_, value) {
			if(value=='Custom')return;
			var parts = value.split(' x '); widthInput.text = parts[0]; heightInput.text = parts[1];
		}, 280);
		var window = FlxG.stage.window;
		var w = ClientPrefs.data.customResolution ? ClientPrefs.data.windowWidth : window.width;
		var h = ClientPrefs.data.customResolution ? ClientPrefs.data.windowHeight : window.height;
		picker.selectedLabel=presets.contains(w+' x '+h)?w+' x '+h:'Custom';
		label(150, 360, 'Width', 20); label(420, 360, 'Height', 20);
		widthInput = new PsychUIInputText(150, 395, 220, Std.string(w), 22);
		heightInput = new PsychUIInputText(420, 395, 220, Std.string(h), 22);
		fields = [widthInput, heightInput];
		for(field in fields) {field.filterMode = ONLY_NUMERIC; field.maxLength = 4; add(field);}
		add(backend.ui.FunkinMenuBackdrop.button(700, 392, 'Apply', applyResolution, 190, 38));
		add(backend.ui.FunkinMenuBackdrop.button(150, 478, 'Reset to 1280 x 720', function() {
			widthInput.text = '1280'; heightInput.text = '720'; applyResolution();
		}, 280, 38));
		add(backend.ui.FunkinMenuBackdrop.button(700, 478, 'Back', close, 190, 38));
		status = label(150, 550, 'Enter: apply   Tab: next field   Escape: back\nOversized windows are fitted to the current display.', 18);
		add(picker);
	}
	function label(x:Float, y:Float, text:String, size:Int):FlxText
	{
		var item = new FlxText(x, y, FlxG.width - x - 100, text, size);
		item.setFormat(Paths.font('vcr.ttf'), size, FlxColor.WHITE,LEFT,OUTLINE,FlxColor.BLACK); add(item); return item;
	}
	function applyResolution():Void
	{
		var size = WindowResolution.parse(widthInput.text, heightInput.text);
		if(size == null) {status.text = 'Width must be 320-7680 and height must be 180-4320.\nEnter whole numbers.'; return;}
		PsychUIInputText.focusOn = null;
		var applied = WindowResolution.apply(size);
		ClientPrefs.data.customResolution = true;
		ClientPrefs.data.windowWidth = applied.width;
		ClientPrefs.data.windowHeight = applied.height;
		FlxG.save.data.fullscreen = false;
		ClientPrefs.saveSettings();
		ClientPrefs.toggleVolumeKeys(false);
		widthInput.text = Std.string(applied.width); heightInput.text = Std.string(applied.height);
		status.text = 'Applied ' + applied.width + ' x ' + applied.height + '.\nThis window size will be restored when you start the game.';
	}
	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		if(!ready) {ready = true; return;}
		if(FlxG.keys.justPressed.ESCAPE || (PsychUIInputText.focusOn == null && controls.BACK)) close();
		else if(FlxG.keys.justPressed.ENTER) applyResolution();
		else if(FlxG.keys.justPressed.TAB) PsychUIInputText.focusOn = fields[(fields.indexOf(PsychUIInputText.focusOn) + 1) % fields.length];
	}
	override function destroy():Void
	{
		PsychUIInputText.focusOn = null;
		FlxG.mouse.visible = previousMouse;
		ClientPrefs.toggleVolumeKeys(true);
		super.destroy();
	}
}
