// REQUIRES:
//
//      onRespawnCommand() to be called in onCommand()
//
//  implementation of:
//
//      bool canChangeClass( CBlob@ this, CBlob @caller )
//
// Tag: "change class sack inventory" - if you want players to have previous items stored in sack on class change
// Tag: "change class store inventory" - if you want players to store previous items in this respawn blob

/*
 Zombie fortress modifications for this base script
	* API for class change -> easy use outside of this script
	* For status effects to be carried over through class switch
*/

#include "ClassSelectMenu.as"
#include "KnockedCommon.as"
#include "EquipmentCommon.as"

bool canChangeClass(CBlob@ this, CBlob@ blob)
{
    if (blob.hasTag("switch class")) return false;

	Vec2f tl, br, _tl, _br;
	this.getShape().getBoundingRect(tl, br);
	blob.getShape().getBoundingRect(_tl, _br);
	return br.x > _tl.x
	       && br.y > _tl.y
	       && _br.x > tl.x
	       && _br.y > tl.y;

}

// default classes
void InitClasses(CBlob@ this)
{
	AddIconToken("$change_class$", "/GUI/InteractionIcons.png", Vec2f(32, 32), 12, 2);
	addPlayerClass(this, "Builder", "$builder_class_icon$", "builder", "Build ALL the towers.");
	addPlayerClass(this, "Knight", "$knight_class_icon$", "knight", "Hack and Slash.");
	addPlayerClass(this, "Archer", "$archer_class_icon$", "archer", "The Ranged Advantage.");
	this.addCommandID("change class");
}

void BuildRespawnMenuFor(CBlob@ this, CBlob @caller)
{
	PlayerClass[]@ classes;
	this.get("playerclasses", @classes);

	if (caller !is null && caller.isMyPlayer() && classes !is null)
	{
		CGridMenu@ menu = CreateGridMenu(caller.getScreenPos() + Vec2f(24.0f, caller.getRadius() * 1.0f + 48.0f), this, Vec2f(classes.length * CLASS_BUTTON_SIZE, CLASS_BUTTON_SIZE), getTranslatedString("Swap class"));
		if (menu !is null)
		{
			addClassesToMenu(this, menu, caller.getNetworkID());
		}
	}
}

void buildSpawnMenu(CBlob@ this, CBlob@ caller)
{
	AddIconToken("$builder_class_icon$", "GUI/MenuItems.png", Vec2f(32, 32), 8, caller.getTeamNum());
	AddIconToken("$knight_class_icon$", "GUI/MenuItems.png", Vec2f(32, 32), 12, caller.getTeamNum());
	AddIconToken("$archer_class_icon$", "GUI/MenuItems.png", Vec2f(32, 32), 16, caller.getTeamNum());
	BuildRespawnMenuFor(this, caller);
}

void onRespawnCommand(CBlob@ this, u8 cmd, CBitStream@ params)
{
	if (cmd == this.getCommandID("change class") && isServer())
	{
		CPlayer@ player = getNet().getActiveCommandPlayer();
		if (player is null) return;

		CBlob@ caller = player.getBlob();
		if (caller is null) return;

		u8 id;
		if (!params.saferead_u8(id)) return;

		if (!canChangeClass(this, caller)) return;

		// Don't spam the server with class change
		if (caller.getTickSinceCreated() < 10) return;

		string classconfig = "knight";

		PlayerClass[]@ classes;
		if (this.get("playerclasses", @classes)) // Multiple classes available?
		{
			if (id >= classes.size())
			{
				warn("Bad class ID " + id + ", ignoring request of player " + player.getUsername());
				return;
			}

			classconfig = classes[id].configFilename;
		}
		else if (this.exists("required class")) // Maybe single class available?
		{
			classconfig = this.get_string("required class");
		}
		else // No classes available
		{
			return;
		}

		server_ChangeClass(this, caller, classconfig);
	}
}

CBlob@ server_ChangeClass(CBlob@ this, CBlob@ caller, const string&in classconfig)
{
	CInventory@ inv = caller.getInventory();
	if (inv !is null)
	{
		if (this.hasTag("change class drop inventory"))
		{
			while (inv.getItemsCount() > 0)
			{
				CBlob@ item = inv.getItem(0);
				caller.server_PutOutInventory(item);
			}
		}
		else if (this.hasTag("change class store inventory"))
		{
			if (this.getInventory() !is null)
			{
				caller.MoveInventoryTo(this);
			}
			else // find a storage
			{
				PutInvInStorage(caller);
			}
		}
	}

	return server_ChangeClass(caller, classconfig);
}

CBlob@ server_ChangeClass(CBlob@ caller, const string&in classconfig)
{
	return server_ChangeClass(caller, caller.getPosition(), classconfig);
}

CBlob@ server_ChangeClass(CBlob@ caller, Vec2f position, const string&in classconfig)
{
	CBlob@ newBlob = server_CreateBlobNoInit(classconfig);
	if (newBlob is null) return null;

	newBlob.server_setTeamNum(caller.getTeamNum());
	newBlob.setPosition(position);

	// Keep track of our original blob netid if bot
	CPlayer@ player = caller.getPlayer();
	if (player is null || player.isBot())
	{
		const u32 netid = caller.exists("previous blob netid") ? caller.get_u32("previous blob netid") : caller.getNetworkID();
		newBlob.set_u32("previous blob netid", netid);
	}

	newBlob.Init();

	// Keep inventory
	CInventory@ inv = caller.getInventory();
	if (inv !is null && inv.getItemsCount() > 0)
	{
		caller.MoveInventoryTo(newBlob);
	}

	// Set health to be same ratio
	const f32 healthratio = caller.getHealth() / caller.getInitialHealth();
	newBlob.server_SetHealth(newBlob.getInitialHealth() * healthratio);

	// Copy air
	if (caller.exists("air_count"))
	{
		newBlob.set_u8("air_count", caller.get_u8("air_count"));
		newBlob.Sync("air_count", true);
	}

	// Copy stun
	if (isKnockable(caller))
	{
		setKnocked(newBlob, getKnockedRemaining(caller));
	}

	// No extra immunity after class change
	if (caller.exists("spawn immunity time"))
	{
		newBlob.set_u32("spawn immunity time", caller.get_u32("spawn immunity time"));
		newBlob.Sync("spawn immunity time", true);
	}

	// Transfer equipment over
	server_TransferEquipment(caller, newBlob);

	// Plug the soul
	newBlob.server_SetPlayer(player);

	caller.Tag("switch class");
	caller.server_SetPlayer(null);
	caller.server_Die();
	return newBlob;
}

void PutInvInStorage(CBlob@ blob)
{
	CBlob@[] storages;
	if (!getBlobsByTag("storage", @storages)) return;

	for (uint step = 0; step < storages.length; ++step)
	{
		CBlob@ storage = storages[step];
		if (storage.getTeamNum() == blob.getTeamNum())
		{
			blob.MoveInventoryTo(storage);
			return;
		}
	}
}

const bool enable_quickswap = false;
void CycleClass(CBlob@ this, CBlob@ blob)
{
	// Unused for ZF
}
