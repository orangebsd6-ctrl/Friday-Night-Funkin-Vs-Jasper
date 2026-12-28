package backend;

#if (windows && sys)
import haxe.io.Bytes;
import sys.io.File;
import sys.net.Host;
import sys.net.Socket;
import sys.thread.Thread;

class FridayNight64Server
{
	static inline final PORT:Int = 42764;
	var listener:Socket;
	var rom:String;
	var token:String;
	var gameId:String;
	var running:Bool = false;
	public var url(default, null):String;

	public function new(romPath:String)
	{
		rom = romPath;
		gameId = haxe.crypto.Md5.make(File.getBytes(rom)).toHex().substr(0, 7);
		token = StringTools.hex(Std.random(0x3fffffff), 8) + StringTools.hex(Std.random(0x3fffffff), 8);
		listener = new Socket();
		listener.bind(new Host('127.0.0.1'), PORT);
		listener.listen(8);
		url = 'http://127.0.0.1:$PORT/$token/';
		running = true;
		Thread.create(serve);
	}

	function serve():Void
	{
		while(running)
		{
			var client:Socket = null;
			try
			{
				client = listener.accept();
				client.setTimeout(5);
				var line = client.input.readLine();
				var request = line.split(' ');
				var path = request.length > 1 ? request[1].split('?')[0] : '';
				var header = '';
				do { header = client.input.readLine(); } while(header != '' && header != '\r');
				var headOnly = request[0] == 'HEAD';
				if(request[0] != 'GET' && !headOnly) reply(client, 405, 'text/plain', Bytes.ofString('Method not allowed'));
				else if(path == '/$token/' || path == '/$token/index.html') reply(client, 200, 'text/html; charset=utf-8', Bytes.ofString(page()), headOnly);
				else if(path == '/$token/rom.z64') sendRom(client, headOnly);
				else reply(client, 404, 'text/plain', Bytes.ofString('Not found'), headOnly);
			}
			catch(_:Dynamic) {}
			if(client != null) try client.close() catch(_:Dynamic) {}
		}
	}

	function reply(client:Socket, status:Int, type:String, data:Bytes, headOnly:Bool = false):Void
	{
		client.output.writeString('HTTP/1.1 $status ${status == 200 ? "OK" : "Error"}\r\nContent-Type: $type\r\nContent-Length: ${data.length}\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n');
		if(!headOnly) client.output.writeFullBytes(data, 0, data.length);
		client.output.flush();
	}

	function sendRom(client:Socket, headOnly:Bool):Void
	{
		var length = sys.FileSystem.stat(rom).size;
		if(headOnly)
		{
			client.output.writeString('HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\nContent-Length: $length\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n');
			client.output.flush();
			return;
		}
		var input = File.read(rom, true);
		try
		{
			client.output.writeString('HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\nContent-Length: $length\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n');
			var buffer = Bytes.alloc(65536);
			var remaining = length;
			while(remaining > 0)
			{
				var n = input.readBytes(buffer, 0, Std.int(Math.min(buffer.length, remaining)));
				if(n <= 0) break;
				client.output.writeFullBytes(buffer, 0, n);
				remaining -= n;
			}
			client.output.flush();
		}
		catch(e:Dynamic) { input.close(); throw e; }
		input.close();
	}

	function page():String
	{
		return '<!doctype html><html><head><meta charset="utf-8"><style>html,body{margin:0;width:100%;height:100%;background:#080811;color:white;font:16px sans-serif}#game{width:100%;height:calc(100% - 42px)}#bar{height:42px;display:flex;align-items:center;gap:20px;padding:0 12px}button{padding:5px 16px}#status{color:#ddd}</style></head><body><div id="bar"><button id="back">Back to Jasper</button><b>FridayNight64</b><span id="status">Loading emulator from EmulatorJS...</span></div><div id="game"></div><script>const send=m=>{if(window.chrome&&chrome.webview)chrome.webview.postMessage(m)};let leaving=false;async function leave(){if(leaving)return;leaving=true;document.getElementById("status").textContent="Saving...";try{let m=window.EJS_emulator&&window.EJS_emulator.gameManager;if(m)await Promise.race([Promise.resolve(m.saveSaveFiles()),new Promise(r=>setTimeout(r,2000))])}catch(e){}send("exit")}document.getElementById("back").onclick=leave;window.addEventListener("keydown",e=>{if(e.key==="F10"){e.preventDefault();leave()}});window.EJS_player="#game";window.EJS_core="n64";window.EJS_gameID=0x$gameId;window.EJS_gameName="FridayNight64-$gameId";window.EJS_gameUrl="rom.z64";window.EJS_pathtodata="https://cdn.emulatorjs.org/stable/data/";window.EJS_startOnLoaded=true;window.EJS_fixedSaveInterval=7000;window.EJS_askBeforeExit=false;window.EJS_onGameStart=()=>{document.getElementById("status").textContent="Running — F10 returns to Jasper";send("started")};window.EJS_onExit=leave;window.onerror=(m)=>{document.getElementById("status").textContent="Emulator error: "+m;send("error: "+m)};</script><script src="https://cdn.emulatorjs.org/stable/data/loader.js" onerror="document.getElementById(\'status\').textContent=\'Could not download EmulatorJS. Check your connection.\';"></script></body></html>';
	}

	public function close():Void
	{
		running = false;
		if(listener != null) try listener.close() catch(_:Dynamic) {}
		listener = null;
	}
}
#end
