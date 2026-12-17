// scroll script that revives a player within a radius

#include "GenericButtonCommon.as"
#include "Zombie_Translation.as"
#include "ScrollReviveCommon.as"

void onInit(CBlob@ this)
{
	this.addCommandID("server_revive");
	this.addCommandID("client_revive");

	this.set_f32("scroll_range", revive_scroll_radius);

	this.SetMapEdgeFlags(CBlob::map_collide_sides | CBlob::map_collide_down | CBlob::map_collide_nodeath);
}

void GetButtonsFor(CBlob@ this, CBlob@ caller)
{
	if (!canSeeButtons(this, caller) || (this.getPosition() - caller.getPosition()).Length() > 50.0f) return;

	CBitStream params;
	params.write_bool(false);
	caller.CreateGenericButton(11, Vec2f_zero, this, this.getCommandID("server_revive"), desc(Translate("ScrollRevive")), params);
}

void onCommand(CBlob@ this, u8 cmd, CBitStream@ params)
{
	if (cmd == this.getCommandID("server_revive") && isServer())
	{
		CPlayer@ player = getNet().getActiveCommandPlayer();
		if (player is null) return;

		CBlob@ caller = player.getBlob();
		if (caller is null) return;

		bool self_revive;
		if (!params.saferead_bool(self_revive)) return;

		server_UseRevivalScroll(this, caller, player, self_revive);
	}
	else if (cmd == this.getCommandID("client_revive") && isClient())
	{
		Vec2f pos;
		if (!params.saferead_Vec2f(pos)) return;

		ReviveEffects(pos);
	}
}

void onThisRemoveFromInventory(CBlob@ this, CBlob@ blob)
{
	if (!isServer()) return;

	if (!blob.hasTag("player") || blob.hasTag("revived")) return;

	// Hacky method to revive players in the void;
	// Items inside inventories are removed prior to onDie being called,
	// mwhich is why onThisRemoveFromInventory is used instead

	// This method is slightly buggy, as some items end up deleted in the void!
	// But perhaps that is somewhat balanced and we can call it a 'feature'
	if (blob.getPosition().y > getMap().getMapDimensions().y)
	{
		blob.Tag("revived");
		server_UseRevivalScroll(this, blob, blob.getPlayer(), true);
	}
}
