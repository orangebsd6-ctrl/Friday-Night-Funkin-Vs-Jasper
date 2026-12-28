package debug;

import flixel.FlxG;
import openfl.text.TextField;
import openfl.text.TextFormat;
import openfl.system.Capabilities;

class FPSCounter extends TextField
{
    public static inline var ENGINE_VERSION:String = 'JASPER ' + backend.UpdateManager.VERSION;
    public static final styles:Array<String> = ['Jasper', 'H-Slice+JS', 'JS Engine'];
    public var currentFPS(default, null):Int = 0;
    public var memoryMegas(get, never):Float;
    var times:Array<Float> = [];
    var deltaTimeout:Float = 0;
    var memory:MemoryMonitor = new MemoryMonitor();
    var peakBytes:Float = 0;
    var lastStyle:String;
    static var fontNames:Map<String, String> = [];

    public function new(x:Float = 10, y:Float = 10, color:Int = 0xFFFFFFFF)
    {
        super();
        this.x = x; this.y = y;
        selectable = mouseEnabled = false;
        autoSize = LEFT;
        multiline = true;
        backgroundColor = 0x000000;
        text = "Jasper Engine for FNF";
    }

    private override function __enterFrame(deltaTime:Float):Void
    {
        final now = haxe.Timer.stamp() * 1000;
        memory.update(now / 1000);
        peakBytes = Math.max(peakBytes, memory.bytes);
        times.push(now);
        while(times.length > 0 && times[0] < now - 1000) times.shift();
        deltaTimeout += deltaTime;
        if(deltaTimeout < Math.max(50, Math.min(1000, backend.ClientPrefs.data.fpsCounterRefresh))) return;
        currentFPS = Std.int(Math.min(times.length, FlxG.drawFramerate));
        updateText();
        deltaTimeout = 0;
    }

    public dynamic function updateText():Void
    {
        var style = backend.ClientPrefs.data.fpsCounterStyle;
        if(!styles.contains(style)) style = 'Jasper';
        if(lastStyle != style)
        {
            var font = style == 'H-Slice+JS' ? 'fps.ttf' : 'hslice-vcr.ttf';
            var fontName = '_sans';
            if(style != 'Jasper')
            {
                if(!fontNames.exists(font))
                {
                    var loaded = #if sys openfl.text.Font.fromFile(backend.Paths.font(font)) #else openfl.Assets.getFont(backend.Paths.font(font)) #end;
                    if(loaded != null) {openfl.text.Font.registerFont(loaded); fontNames.set(font, loaded.fontName);}
                }
                if(fontNames.exists(font)) fontName = fontNames.get(font);
            }
            defaultTextFormat = new TextFormat(fontName, style == 'JS Engine' ? 14 : 16, 0xFFFFFF);
            background = style == 'Jasper';
            lastStyle = style;
        }
        var stateName = getCurrentState();
        var used = MemoryMonitor.format(memory.bytes);
        switch(style)
        {
            case 'H-Slice+JS':
                var gc = #if cpp cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_USAGE) #else openfl.system.System.totalMemory #end;
                var context = FlxG.stage.window.context;
                var vsync = context != null && context.attributes != null && context.attributes.vsync == true;
                text = 'FPS: ' + currentFPS + (vsync ? ' - VSync' : ' - No VSync') + '\nRAM: ' + used + ' / GC: ' + MemoryMonitor.format(gc)
                    + '\nOS: ' + Capabilities.os + '\nVersion: ' + ENGINE_VERSION + '\nState: ' + stateName;
            case 'JS Engine':
                text = 'FPS: ' + currentFPS + '\nMemory: ' + used + ' / Peak: ' + MemoryMonitor.format(peakBytes)
                    + '\nCurrent state: ' + stateName + '\nOS: ' + Capabilities.os + '\nVersion: ' + ENGINE_VERSION;
            default:
                text = 'FPS: ' + currentFPS + '\nMemory: ' + used + '\nOS: ' + Capabilities.os
                    + '\nEngine Version: ' + ENGINE_VERSION + '\nCurrent State: ' + stateName;
        }
        var ratio = currentFPS / Math.max(1, FlxG.drawFramerate);
        if(style == 'H-Slice+JS')
        {
            var amount = Math.max(0, Math.min(1, ratio * 2));
            var green = Std.int(Math.min(1, amount * 2) * 255);
            var blue = Std.int(Math.max(0, amount * 2 - 1) * 255);
            textColor = 0xFF0000 | green << 8 | blue;
        }
        else if(style == 'JS Engine')
            textColor = ratio <= 0.25 ? 0xFF0000 : ratio <= 1 / 3 ? 0xFFA500 : ratio <= 0.5 ? 0xFFFF00 : 0xFFFFFF;
        else textColor = ratio < 0.5 ? 0xFF5555 : ratio < 0.75 ? 0xFFFF55 : 0xFFFFFF;
    }

    function getCurrentState():String
    {
        if(FlxG.state == null) return 'None';
        var name = Type.getClassName(Type.getClass(FlxG.state));
        if(name == null) return 'Unknown';
        return name.split('.').pop();
    }
    inline function get_memoryMegas():Float return memory.bytes / 1024 / 1024;
}
