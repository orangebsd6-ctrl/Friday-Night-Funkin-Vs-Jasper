package states.stages;

import backend.StageData.StageFile;
import objects.Character;
import openfl.display.BitmapData;
import openfl.geom.Vector3D;
import flixel.graphics.frames.FlxFrame;
import shaders.ChromeWorld3DShader;

/** Compiled stage, selected with SONG.stage = "chrome3d". No runtime mod required. */
class ChromeWorld3D extends BaseStage
{
    public var orbitAmount:Float = 0.12;
    public var orbitSpeed:Float = 0.18;
    var clock:Float = 0;
    var surface:ChromeWorldSurface;
    var worldShader:ChromeWorld3DShader;
    var playerTexture:ChromeActorTexture;
    var opponentTexture:ChromeActorTexture;
    var startFollowX:Float;
    var startFollowY:Float;
    var focusX:Float = 0;
    var focusY:Float = 0;
    var emptyTexture:BitmapData;

    public static function stageFile():StageFile
    {
        var data = backend.StageData.dummy();
        data.defaultZoom = 1;
        data.boyfriend = [770, 100];
        data.opponent = [100, 100];
        data.hide_girlfriend = true;
        data.objects = [
            {type: "chromeWorld3D"},
            {type: "dadGroup"},
            {type: "boyfriendGroup"}
        ];
        return data;
    }

    override function createPost()
    {
        // Normal animated sprites remain active for gameplay. Only their drawing is
        // redirected to texture inputs; visibility and alpha still belong to the song.
        surface = new ChromeWorldSurface(this);
        surface.makeGraphic(FlxG.width, FlxG.height, 0xFF8CB7D5);
        surface.scrollFactor.set(0, 0);
        surface.cameras = [camGame];
        insert(0, surface);
        startFollowX = camFollow.x;
        startFollowY = camFollow.y;
        if (!ClientPrefs.data.shaders)
        {
            // Keep both normal characters visible if the native renderer is disabled.
            FlxG.log.warn("Chrome3D requires shaders for its 3D scene. Enable shaders in Options.");
            return;
        }
        emptyTexture = new BitmapData(1, 1, true, 0);
        playerTexture = new ChromeActorTexture(2.25, 3.0);
        opponentTexture = new ChromeActorTexture(-2.35, 3.8);
        worldShader = new ChromeWorld3DShader();
        worldShader.uBoyfriend.filter = LINEAR;
        worldShader.uOpponent.filter = LINEAR;
        worldShader.uBoyfriend.input = emptyTexture;
        worldShader.uOpponent.input = emptyTexture;
        surface.shader = worldShader;
        syncScene();
    }

    override function update(elapsed:Float)
    {
        super.update(elapsed);
        clock += elapsed;
        if (surface == null) return;
        // The engine camera remains responsible for sections, zoom, and camera events.
        // Its focus steers the shared 3D view instead of sliding a flat background.
        var blend = 1 - Math.exp(-elapsed * 3);
        focusX += ((camFollow.x - startFollowX) * 0.0018 - focusX) * blend;
        focusY += ((camFollow.y - startFollowY) * -0.0012 - focusY) * blend;
    }

    public function syncScene():Void
    {
        if (worldShader == null) return;
        var yaw = Math.sin(clock * orbitSpeed) * orbitAmount;
        var eye = new Vector3D(Math.sin(yaw) * 9, 1.65 + Math.sin(clock * 0.13) * 0.07,
            -Math.cos(yaw) * 9);
        var target = new Vector3D(focusX, 2.1 + focusY, 0);
        var forward = target.subtract(eye);
        forward.normalize();
        var right = new Vector3D(0, 1, 0).crossProduct(forward);
        right.normalize();
        var up = forward.crossProduct(right);
        up.normalize();
        worldShader.uEye.value = [eye.x, eye.y, eye.z];
        worldShader.uForward.value = [forward.x, forward.y, forward.z];
        worldShader.uRight.value = [right.x, right.y, right.z];
        worldShader.uUp.value = [up.x, up.y, up.z];
        worldShader.uTime.value = [clock];
        worldShader.uAspect.value = [FlxG.width / FlxG.height];
        var playerFrame = playerTexture.capture(boyfriend);
        var opponentFrame = opponentTexture.capture(dad);
        worldShader.uBoyfriend.input = playerFrame != null ? playerFrame : emptyTexture;
        worldShader.uOpponent.input = opponentFrame != null ? opponentFrame : emptyTexture;
        worldShader.uBFRect.value = playerTexture.rect;
        worldShader.uDadRect.value = opponentTexture.rect;
        worldShader.uVisible.value = [playerFrame != null && boyfriend.visible ? 1.0 : 0.0,
            opponentFrame != null && dad.visible ? 1.0 : 0.0];
        worldShader.uFlip.value = [boyfriend.flipX ? 1.0 : 0.0, dad.flipX ? 1.0 : 0.0];
        worldShader.uOpacity.value = [boyfriend.alpha, dad.alpha];
    }

    override function destroy()
    {
        releaseScene();
        super.destroy();
    }

    public function releaseScene():Void
    {
        if (surface != null) surface.owner = null;
        if (worldShader != null)
        {
            worldShader.uBoyfriend.input = null;
            worldShader.uOpponent.input = null;
        }
        if (playerTexture != null) playerTexture.destroy();
        if (opponentTexture != null) opponentTexture.destroy();
        if (emptyTexture != null) emptyTexture.dispose();
        playerTexture = null;
        opponentTexture = null;
        emptyTexture = null;
        worldShader = null;
        surface = null;
    }
}

/** Capture just before rendering, after the engine has advanced the singing frames. */
private class ChromeWorldSurface extends FlxSprite
{
    public var owner:ChromeWorld3D;
    public function new(owner:ChromeWorld3D)
    {
        super();
        this.owner = owner;
    }
    override function draw():Void
    {
        if (owner != null) owner.syncScene();
        super.draw();
    }
    override function destroy():Void
    {
        // The stage editor destroys its sprites directly rather than stage callbacks.
        if (owner != null) owner.releaseScene();
        super.destroy();
    }
}

/** A bounded frame cache, including untrimmed atlas frames and animation offsets. */
private class ChromeActorTexture
{
    public var rect:Array<Float> = [0, 0, 1, 1];
    var anchorX:Float;
    var targetHeight:Float;
    var character:Character;
    var previousCameras:Array<FlxCamera>;
    var cache:Map<FlxFrame, BitmapData> = new Map();
    var order:Array<FlxFrame> = [];
    var baseCenter:Float;
    var baseBottom:Float;
    var pixelsPerUnit:Float = 150;

    public function new(anchorX:Float, targetHeight:Float)
    {
        this.anchorX = anchorX;
        this.targetHeight = targetHeight;
    }

    public function capture(source:Character):BitmapData
    {
        if (source != character)
        {
            release();
            character = source;
            if (source == null) return null;
            previousCameras = source.cameras;
            pixelsPerUnit = Math.max(source.frameHeight * source.scale.y / targetHeight, 1);
            baseCenter = topX(source) + source.frameWidth * source.scale.x * 0.5;
            baseBottom = topY(source) + source.frameHeight * source.scale.y;
        }
        if (source == null || source.frame == null || source.frames == null) return null;
        #if flxanimate
        // Animate atlases do not expose FlxFrame textures. Keep their normal renderer.
        if (source.isAnimateAtlas) return null;
        #end
        source.cameras = [];
        var frame = source.frame;
        var bitmap = cache.get(frame);
        if (bitmap == null)
        {
            bitmap = frame.paint();
            cache.set(frame, bitmap);
            order.push(frame);
            if (order.length > 24)
            {
                var oldest = order.shift();
                cache.get(oldest).dispose();
                cache.remove(oldest);
            }
        }
        rect = [anchorX + (topX(source) + source.frameWidth * source.scale.x * 0.5 - baseCenter) / pixelsPerUnit,
            (baseBottom - topY(source) - source.frameHeight * source.scale.y) / pixelsPerUnit,
            source.frameWidth * source.scale.x / pixelsPerUnit,
            source.frameHeight * source.scale.y / pixelsPerUnit];
        return bitmap;
    }

    inline function topX(source:Character):Float
        return source.x - source.offset.x + source.origin.x * (1 - source.scale.x);
    inline function topY(source:Character):Float
        return source.y - source.offset.y + source.origin.y * (1 - source.scale.y);

    function release():Void
    {
        if (character != null && character.exists) character.cameras = previousCameras;
        for (bitmap in cache) bitmap.dispose();
        cache.clear();
        order.resize(0);
    }

    public function destroy():Void
    {
        release();
        character = null;
    }
}
