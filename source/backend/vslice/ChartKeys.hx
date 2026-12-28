package backend.vslice;

#if sys
import sys.io.File;
import haxe.io.Bytes;

/** Legacy metadata can omit difficulties. Read only direct array keys of "notes",
    skipping note objects and strings in a fixed-size input buffer. */
class ChartKeys
{
	public static function read(path:String):Array<String>
	{
		var input = File.read(path);
		var buffer = Bytes.alloc(32768);
		var result:Array<String> = [];
		var depth = 0;
		var notes = false;
		var quoted = false;
		var escaped = false;
		var token:haxe.io.BytesBuffer = null;
		var key:String = null;
		try
		{
			while(true)
			{
				var count = input.readBytes(buffer, 0, buffer.length);
				if(count == 0) break;
				for(i in 0...count)
				{
					var c = buffer.get(i);
					if(quoted)
					{
						if(c == 34 && !escaped)
						{
							quoted = false;
							if(token != null) key = haxe.Json.parse('"' + token.getBytes().toString() + '"');
							token = null;
						}
						else
						{
							if(token != null) token.addByte(c);
							escaped = c == 92 && !escaped;
						}
						continue;
					}
					switch(c)
					{
						case 34:
							quoted = true;
							escaped = false;
							token = depth == 1 || (notes && depth == 2) ? new haxe.io.BytesBuffer() : null;
						case 123, 91:
							if(depth == 1) notes = key == 'notes' && c == 123;
							if(notes && depth == 2 && c == 91 && key != null) result.push(key);
							key = null;
							depth++;
						case 125, 93:
							depth--;
							if(depth < 2) notes = false;
							key = null;
						case 44: key = null;
					}
				}
			}
		}
		catch(_:haxe.io.Eof) {}
		catch(e:Dynamic) { input.close(); throw e; }
		input.close();
		return result;
	}
}
#end
