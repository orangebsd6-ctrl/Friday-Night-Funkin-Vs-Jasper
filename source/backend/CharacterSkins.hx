package backend;

import objects.Character;

typedef CharacterSkin = {var mod:String;var character:String;var file:String;var name:String;}

/** Skins borrow character art only. No mod activation, song replacement or scripts. */
class CharacterSkins
{
	public static var catalog:Map<String,Array<CharacterSkin>> = [];
	static var aliases:Map<String,String> = [];
	public static var disabled:Bool = false;
	public static function refresh():Array<String>
	{
		catalog=[];var ids:Array<String>=[];
		#if MODS_ALLOWED
		var root=Paths.getSharedPath('characters');
		var names=FileSystem.readDirectory(root);names.sort(Reflect.compare);
		for(name in names)
		{
			if(!name.endsWith('.json'))continue;
			var id=name.substr(0,name.length-5);var base:Dynamic;
			try {base=haxe.Json.parse(File.getContent(root+'/'+name));}catch(e:Dynamic){continue;}
			var skins:Array<CharacterSkin>=[];
			for(mod in Mods.getModDirectories())
			{
				var file=VSliceMods.resolve(mod,'characters/'+name);if(file==null)continue;
				try
				{
					var data:Dynamic=haxe.Json.parse(File.getContent(file));
					if(!compatible(base,data) || !hasArt(mod,data))continue;
					var pack=Mods.getPack(mod);
					skins.push({mod:mod,character:id,file:file,name:pack!=null && pack.name!=null?pack.name:mod});
				}
				catch(e:Dynamic){trace('Skipping skin '+file+': '+e);}
			}
			if(skins.length>0){skins.sort((a,b)->Reflect.compare(a.name.toLowerCase(),b.name.toLowerCase()));catalog.set(id,skins);ids.push(id);}
		}
		#end
		return ids;
	}
	public static function compatible(base:Dynamic, skin:Dynamic):Bool
	{
		if(base==null || skin==null || !Std.isOfType(skin.image,String) || !Std.isOfType(skin.animations,Array))return false;
		var source=backend.vslice.Format.list(base.animations);var target=backend.vslice.Format.list(skin.animations);
		for(anim in source)
		{
			// Required motion names must remain usable by the base game's charts.
			if(anim.anim==null)continue;
			var found=false;for(other in target)if(other.anim==anim.anim && other.name!=null){found=true;break;}
			if(!found)return false;
		}
		return target.length>0;
	}
	static function hasArt(mod:String,data:Dynamic):Bool
	{
		for(image in (cast data.image:String).split(','))
			if(VSliceMods.resolve(mod,'images/'+image.trim()+'.png')==null || VSliceMods.resolve(mod,'images/'+image.trim()+'.xml')==null)return false;
		return true;
	}
	public static function resolve(key:String):String return aliases.get(key);
	static function imageAlias(mod:String,path:String):String
	{
		var alias='__jasper_skin/'+mod+'/'+path;
		for(ext in ['png','xml','txt','json'])
		{
			var file=VSliceMods.resolve(mod,'images/'+path+'.'+ext);
			if(file!=null)aliases.set('images/'+alias+'.'+ext,file);
		}
		return alias;
	}
	public static function document(skin:CharacterSkin):Dynamic
	{
		var data:Dynamic=Character.normalizeCharacterFile(haxe.Json.parse(File.getContent(skin.file)),skin.character);
		data.image=[for(image in (cast data.image:String).split(','))imageAlias(skin.mod,image.trim())].join(',');
		var icon=Std.string(data.healthicon);
		for(key in ['icons/'+icon,'icons/icon-'+icon])
		{
			var file=VSliceMods.resolve(skin.mod,'images/'+key+'.png');
			if(file!=null)
			{
				data.healthicon='__jasper_skin/'+skin.mod+'/'+skin.character;
				aliases.set('images/icons/'+data.healthicon+'.png',file);break;
			}
		}
		return data;
	}
	public static function selected(id:String,path:String):Dynamic
	{
		if(disabled || ClientPrefs.data.characterSkins==null || !ClientPrefs.data.characterSkins.exists(id))return null;
		// A mod's own definition always wins over a cosmetic base-game skin.
		if(!path.startsWith('assets/'))return null;
		var mod=ClientPrefs.data.characterSkins.get(id);
		var file=VSliceMods.resolve(mod,'characters/'+id+'.json');if(file==null)return null;
		try
		{
			var base=haxe.Json.parse(File.getContent(Paths.getSharedPath('characters/'+id+'.json')));
			var data:Dynamic=haxe.Json.parse(File.getContent(file));
			if(!compatible(base,data) || !hasArt(mod,data))return null;
			var skin=document({mod:mod,character:id,file:file,name:mod});
			skin.vocals_file=base.vocals_file==null?'':base.vocals_file;
			return skin;
		}
		catch(e:Dynamic){trace('Could not apply character skin: '+e);return null;}
	}
}
