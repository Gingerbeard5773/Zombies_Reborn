// Magic Circle Render
// Gingerbeard @ December 19, 2026

#define CLIENT_ONLY

#include "MagicCircleCommon.as"

void onTick(CBlob@ this)
{
	// This logic is in onTick instead of onInit due to a map loading issue on localhost
	if (!this.hasTag("render_circles"))
	{
		Render::addBlobScript(Render::layer_prehud, this, "MagicCircleRender.as", "RenderMagicCircleFunction");
		this.Tag("render_circles");
	}

	MagicCircle@[]@ circles;
	if (!this.get("magic_circles", @circles)) return;

	for (int i = 0; i < circles.length; i++)
	{
		circles[i].Tick(this);
	}
}

void RenderMagicCircleFunction(CBlob@ this, int id)
{
	MagicCircle@[]@ circles;
	if (!this.get("magic_circles", @circles)) return;

	for (int i = 0; i < circles.length; i++)
	{
		MagicCircle@ circle = circles[i];
		if (circle.current_scale <= 0.0f) continue;

		Vec2f pos = circle.position == Vec2f_zero ? this.getPosition() : circle.position;

		for (int l = 0; l < circle.layers.length; l++)
		{
			MagicCircleLayer@ layer = circle.layers[l];

			const f32 half_width = Texture::width(layer.file_name) * layer.scale * circle.current_scale * 0.5f;
			const f32 half_height = Texture::height(layer.file_name) * layer.scale * circle.current_scale * 0.5f;

			const f32 radians = layer.rotation * Maths::Pi / 180.0f;
			const f32 cos_r = Maths::Cos(radians);
			const f32 sin_r = Maths::Sin(radians);

			// Unrotated corners, relative to the center.
			Vec2f[] corners =
			{
				Vec2f(-half_width, -half_height),
				Vec2f( half_width, -half_height),
				Vec2f( half_width,  half_height),
				Vec2f(-half_width,  half_height)
			};

			Vec2f[] v_pos(4);

			for (int v = 0; v < 4; v++)
			{
				const f32 x = corners[v].x;
				const f32 y = corners[v].y;
				v_pos[v] = pos + Vec2f(x * cos_r - y * sin_r, x * sin_r + y * cos_r);
			}

			Vec2f[] v_uv =
			{
				Vec2f(0, 0),
				Vec2f(1, 0),
				Vec2f(1, 1),
				Vec2f(0, 1)
			};

			SColor[] v_col =
			{
				layer.col,
				layer.col,
				layer.col,
				layer.col
			};

			Render::QuadsColored(layer.file_name, layer.z, v_pos, v_uv, v_col);
		}
	}
}
