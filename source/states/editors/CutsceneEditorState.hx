package states.editors;

import haxe.Json;
import openfl.net.FileReference;
import states.editors.MasterEditorMenu;

class CutsceneEditorState extends MusicBeatState
{
	private var title:FlxText;
	private var info:FlxText;
	private var help:FlxText;
	private var status:FlxText;

	private var songName:String = "untitled";
	private var events:Array<Dynamic> = [];
	private var selectedEvent:Int = 0;

	private var fileRef:FileReference;

	override function create()
	{
		add(new backend.ui.FunkinMenuBackdrop('',0xFF9271FD));
		add(new FlxSprite(24,88).makeGraphic(FlxG.width-48,FlxG.height-205,0xAA000000));

		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Cutscene Editor", null);
		#end

		title = new FlxText(0, 30, FlxG.width, "CUTSCENE EDITOR", 32);
		title.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER);
		add(title);

		info = new FlxText(40, 100, FlxG.width - 80, "", 24);
		info.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, LEFT);
		add(info);

		help = new FlxText(40, FlxG.height - 100, FlxG.width - 80,
			"UP/DOWN: Select Event    |    LEFT/RIGHT: Change Event Time    |    ENTER: Add Event    |    S: Save JSON    |    ESC: Back",
			18);
		help.setFormat(Paths.font("vcr.ttf"), 18, FlxColor.WHITE, CENTER);
		add(help);

		status = new FlxText(40, FlxG.height - 145, FlxG.width - 80, "New cutscene", 18);
		status.setFormat(Paths.font("vcr.ttf"), 18, FlxColor.WHITE, CENTER);
		add(status);

		updateEditorText();

		FlxG.mouse.visible = false;
		super.create();
	}

	override function update(elapsed:Float)
	{
		if (controls.BACK)
		{
			MusicBeatState.switchState(new MasterEditorMenu());
			return;
		}

		if (controls.UI_UP_P)
		{
			if (events.length > 0)
				selectedEvent = FlxMath.wrap(selectedEvent - 1, 0, events.length - 1);

			updateEditorText();
		}

		if (controls.UI_DOWN_P)
		{
			if (events.length > 0)
				selectedEvent = FlxMath.wrap(selectedEvent + 1, 0, events.length - 1);

			updateEditorText();
		}

		if (controls.UI_LEFT_P && events.length > 0)
		{
			var event:Dynamic = events[selectedEvent];
			event.time = Math.max(0, event.time - 0.25);
			updateEditorText();
		}

		if (controls.UI_RIGHT_P && events.length > 0)
		{
			var event:Dynamic = events[selectedEvent];
			event.time += 0.25;
			updateEditorText();
		}

		if (controls.ACCEPT)
		{
			addEvent();
		}

		if (FlxG.keys.justPressed.S)
		{
			saveCutscene();
		}

		super.update(elapsed);
	}

	private function addEvent():Void
	{
		var newEvent:Dynamic = {
			time: events.length == 0 ? 0 : events[events.length - 1].time + 1,
			type: "dialogue",
			character: "bf",
			text: "New Event"
		};

		events.push(newEvent);
		selectedEvent = events.length - 1;

		status.text = "Added event #" + (selectedEvent + 1);
		updateEditorText();
	}

	private function updateEditorText():Void
	{
		var output:String = "Song: " + songName + "\n\n";

		if (events.length == 0)
		{
			output += "No events yet.\n";
			output += "Press ENTER to create your first event.";
		}
		else
		{
			output += "EVENTS\n";
			output += "────────────────────────────────────────\n";

			for (i in 0...events.length)
			{
				var event:Dynamic = events[i];
				var marker:String = i == selectedEvent ? "> " : "  ";

				output += marker
					+ "#" + (i + 1)
					+ "  " + formatTime(event.time)
					+ "  [" + event.type + "]";

				if (event.type == "dialogue")
					output += "  " + event.character + ": " + event.text;

				output += "\n";
			}

			output += "\nSelected Event\n";
			output += "Time: " + formatTime(events[selectedEvent].time);
			output += "\nType: " + events[selectedEvent].type;
			output += "\nCharacter: " + events[selectedEvent].character;
			output += "\nText: " + events[selectedEvent].text;
		}

		info.text = output;
	}

	private function formatTime(time:Float):String
	{
		return StringTools.lpad(Std.string(Math.floor(time / 60)), "0", 2)
			+ ":"
			+ StringTools.lpad(Std.string(Math.floor(time % 60)), "0", 2)
			+ "."
			+ StringTools.lpad(Std.string(Math.floor((time % 1) * 100)), "0", 2);
	}

	private function saveCutscene():Void
	{
		var data:Dynamic = {
			song: songName,
			version: 1,
			events: events
		};

		var json:String = Json.stringify(data, null, "\t");

		fileRef = new FileReference();
		fileRef.save(json, "cutscene.json");

		status.text = "Exporting cutscene.json...";
	}

	override function destroy()
	{
		fileRef = null;
		super.destroy();
	}
}
