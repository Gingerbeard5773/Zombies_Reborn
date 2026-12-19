//Gingerbeard @ August 9, 2024

const string[] equipment =
{
	"head",
	"torso",
	"back"
	//feet
};

//Equipment utilizes funcdefs to remotely activate hooks

funcdef void onEquipHandle(CBlob@, CBlob@);
funcdef void onUnequipHandle(CBlob@, CBlob@);
funcdef void onTickHandle(CBlob@, CBlob@);
funcdef void onTickSpriteHandle(CBlob@, CSprite@);
funcdef f32 onHitHandle(CBlob@, CBlob@, Vec2f, Vec2f, f32, CBlob@, u8);

//shorthand funcdef setting
void addOnEquip(CBlob@ this, onEquipHandle@ handle)                   { this.set("onEquip handle", @handle); }
void addOnUnequip(CBlob@ this, onUnequipHandle@ handle)               { this.set("onUnequip handle", @handle); }
void addOnTickEquipped(CBlob@ this, onTickHandle@ handle)             { this.set("onTickEquipped handle", @handle); }
void addOnTickSpriteEquipped(CBlob@ this, onTickSpriteHandle@ handle) { this.set("onTickSpriteEquipped handle", @handle); }
void addOnHitOwner(CBlob@ this, onHitHandle@ handle)                  { this.set("onHitOwner handle", @handle); }

funcdef void server_EquipHandle(CBlob@, CBitStream@);

void server_EquipBlob(CBlob@ this, CBlob@ equippedblob)
{
	server_EquipAction(this, equippedblob, true, true);
}

void server_UnequipBlob(CBlob@ this, CBlob@ equippedblob, const bool&in put_in_inventory = true)
{
	server_EquipAction(this, equippedblob, false, put_in_inventory);
}

void server_EquipAction(CBlob@ this, CBlob@ equippedblob, const bool&in equip, const bool&in put_in_inventory)
{
	const int index = equipment.find(equippedblob.get_string("equipment_slot"));
	if (index == -1) return;

	CBitStream stream;
	stream.write_u8(index);
	stream.write_netid(equip ? equippedblob.getNetworkID() : 0);
	stream.write_bool(put_in_inventory);
	stream.ResetBitIndex();
	server_EquipHandle@ server_EquipBlob;
	if (this.get("server_Equip handle", @server_EquipBlob)) 
	{
		server_EquipBlob(this, @stream);
	}
}

void server_TransferEquipment(CBlob@ oldblob, CBlob@ newblob)
{
	u16[] ids;
	if (!oldblob.get("equipment_ids", ids)) return;

	u16[]@ new_ids;
	if (!newblob.get("equipment_ids", @new_ids)) return;

	for (u8 i = 0; i < ids.length; i++)
	{
		CBlob@ equippedblob = getBlobByNetworkID(ids[i]);
		if (equippedblob is null) continue;

		server_UnequipBlob(oldblob, equippedblob, false);
		server_EquipBlob(newblob, equippedblob);
	}
}

void EquipBlob(CBlob@ this, CBlob@ equippedblob)
{
	equippedblob.server_DetachFromAll();
	equippedblob.setVelocity(Vec2f(0,0));
	equippedblob.setAngularVelocity(0.0f);
	equippedblob.SetVisible(false);

	SetBlobActive(equippedblob, false);

	equippedblob.SetDamageOwnerPlayer(this.getPlayer());
	equippedblob.set_netid("equipper_id", this.getNetworkID());

	onEquipHandle@ onEquip;
	if (equippedblob.get("onEquip handle", @onEquip))
	{
		onEquip(equippedblob, this);
	}
}

void UnequipBlob(CBlob@ this, CBlob@ equippedblob, const bool&in put_in_inventory = true)
{
	equippedblob.SetVisible(true);
	equippedblob.setPosition(this.getPosition());

	SetBlobActive(equippedblob, true);

	equippedblob.set_netid("equipper_id", 0);

	if (put_in_inventory)
	{
		this.server_PutInInventory(equippedblob);
	}

	onUnequipHandle@ onUnequip;
	if (equippedblob.get("onUnequip handle", @onUnequip))
	{
		onUnequip(equippedblob, this);
	}
}

void SetBlobActive(CBlob@ equippedblob, const bool&in active)
{
	CShape@ shape = equippedblob.getShape();
	shape.server_SetActive(active);
	shape.doTickScripts = active;
	shape.SetGravityScale(active ? 1.0f : 0.0f);
	ShapeConsts@ consts = shape.getConsts();
	consts.collidable = active;
	consts.mapCollisions = active;
}


/// Heads

void LoadNewHead(CBlob@ this, const u8&in new_head)
{
	const u8 old_head = this.exists("override head") ? this.get_u8("override head") : 0;
	if (old_head > 0 && old_head != new_head)
	{
		this.set_u8("old override head", old_head);
	}

	this.set_u8("override head", new_head);
	this.getSprite().RemoveSpriteLayer("head");
}

void LoadOldHead(CBlob@ this)
{
	const u8 head = this.exists("old override head") ? this.get_u8("old override head") : 0;
	this.set_u8("override head", head);
	this.getSprite().RemoveSpriteLayer("head");
}


/// Armor

void LoadArmor(CBlob@ this, CBlob@ equipper, const string&in type)
{
	string spritename = "";
	if (equipper.getName() == "knight")        spritename = "Knight"+type+"Armor";
	else if (equipper.getName() == "builder")  spritename = "Builder"+type+"Armor";
	else if (equipper.getName() == "archer")   spritename = "Archer"+type+"Armor";

	if (!spritename.isEmpty())
	{
		equipper.getSprite().ReloadSprite(spritename, 32, 32, equipper.getTeamNum(), equipper.getSkinNum());
	}
}

void UnloadArmor(CBlob@ this, CBlob@ equipper)
{
	string spritename = "";
	const bool female = equipper.getSexNum() == 1;
	if (equipper.getName() == "knight")        spritename = female ? "KnightFemale" : "KnightMale";
	else if (equipper.getName() == "builder")  spritename = female ? "BuilderFemale" : "BuilderMale";
	else if (equipper.getName() == "archer")   spritename = female ? "ArcherFemale" : "ArcherMale";
	
	if (!spritename.isEmpty())
	{
		equipper.getSprite().ReloadSprite(spritename, 32, 32, equipper.getTeamNum(), equipper.getSkinNum());
	}
}
