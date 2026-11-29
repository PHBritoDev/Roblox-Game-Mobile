"""Contract tests for the V35 Sakura Forest reconstruction."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
WORLD = (ROOT / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")


class SakuraForestV35Tests(unittest.TestCase):
    def test_chunked_3d_terrain_and_no_forbidden_properties(self):
        self.assertIn("terrain:WriteVoxels(", WORLD)
        self.assertIn("local function terrainElevation(x, z)", WORLD)
        self.assertNotIn("terrain.Decoration", WORLD)
        self.assertNotIn("terrain.GrassLength", WORLD)

    def test_five_sakura_archetypes_and_zero_ball_foliage(self):
        for archetype in ('"Horizon"', '"Arching"', '"Weeping"', '"Grove"', '"Hero"'):
            self.assertIn(archetype, WORLD)
        self.assertIn('heroModel.Name = "Grande Sakura das Memorias"', WORLD)
        self.assertIn('"Cerne antigo"', WORLD)
        self.assertIn('"Braco ancestral"', WORLD)
        # Tree builder must never use PartType.Ball for foliage
        tree_section = WORLD.split("local function buildSakuraTree", 1)[1].split("world:SetAttribute(\"AssetSource\"", 1)[0]
        self.assertNotIn("PartType.Ball", tree_section)

    def test_multi_sector_landmarks_present(self):
        for marker in (
            "Pilar Torii Sakura",
            "Cristal da lanterna Sakura",
            "Cascata das Petalas — Nascente Norte",
            "Torre do Santuario das Nuvens",
            "Vale Secreto Bioluminescente",
            "Mirante das Estrelas — Santuario Noroeste",
            "Clareira do Orvalho Dourado — Bosque Leste",
            "Lago do Reflexo — recanto nostalgico",
            "Ponte de madeira antiga",
        ):
            self.assertIn(marker, WORLD)

    def test_mobile_vfx_and_lighting_budget(self):
        self.assertEqual(WORLD.count('Instance.new("PointLight")'), 1)  # helper called 4 times
        self.assertEqual(len(re.findall(r'glow\("[^"]+"', WORLD)), 4)
        self.assertEqual(WORLD.count('Instance.new("ParticleEmitter")'), 1)
        self.assertNotIn("InsertService:LoadAsset", WORLD)
        self.assertNotIn("6933438443", WORLD)
        self.assertNotIn("6432306802", WORLD)

    def test_cylinder_axes_water_alignment_and_fabric_blossoms(self):
        self.assertIn('part("Pilar Torii Sakura", Vector3.new(18.5, 2.3, 2.3)', WORLD)
        self.assertIn('part("Plataforma do mirante", Vector3.new(1.2, 22, 22)', WORLD)
        self.assertIn("CFrame.new(logPos.X, ly + 0.55, logPos.Z) * CFrame.Angles(0, ang, 0)", WORLD)
        self.assertIn("local waterSurfaceY = -4.0", WORLD)
        self.assertIn("Enum.Material.Fabric", WORLD)
        self.assertIn('"Degrau do mirante"', WORLD)

    def test_blender_3d_assets_pbr_textures_and_exports_exist(self):
        blend_file = ROOT / "assets/blender/SakuraForestV35.blend"
        builder_script = ROOT / "tools/blender/build_sakura_assets.py"
        self.assertTrue(blend_file.is_file() and blend_file.stat().st_size > 100_000)
        self.assertTrue(builder_script.is_file() and builder_script.stat().st_size > 10_000)

        for stem in ("SakuraHero", "SakuraArching", "SakuraWeeping", "SakuraGrove", "SakuraHorizon", "SakuraProps"):
            fbx = ROOT / f"assets/blender/exports/{stem}.fbx"
            glb = ROOT / f"assets/blender/exports/{stem}.glb"
            self.assertTrue(fbx.is_file() and fbx.stat().st_size > 10_000, f"Missing/empty {fbx}")
            self.assertTrue(glb.is_file() and glb.stat().st_size > 10_000, f"Missing/empty {glb}")

        for tex_name in (
            "sakura_bark_albedo.png",
            "sakura_bark_normal.png",
            "sakura_bark_roughness.png",
            "sakura_blossom_albedo.png",
            "sakura_blossom_normal.png",
            "sakura_blossom_roughness.png",
            "mossy_rock_albedo.png",
            "mossy_rock_normal.png",
            "mossy_rock_roughness.png",
            "woodland_fern_albedo.png",
            "glow_bloom_albedo.png",
        ):
            tex = ROOT / f"assets/blender/textures/{tex_name}"
            self.assertTrue(tex.is_file() and tex.stat().st_size > 1_000, f"Missing/empty {tex}")

    def test_client_blender_mesh_renderer_falling_petals_and_rojo_projects(self):
        for mod_name in (
            "init.luau",
            "Textures.luau",
            "HeroData.luau",
            "ArchingWeepingData.luau",
            "GroveHorizonData.luau",
            "PropsData.luau",
        ):
            mod_path = ROOT / f"src/shared/SakuraMeshes/{mod_name}"
            self.assertTrue(mod_path.is_file() and mod_path.stat().st_size > 500, f"Missing {mod_path}")

        init_src = (ROOT / "src/shared/SakuraMeshes/init.luau").read_text(encoding="utf-8")
        self.assertIn("FixedSize = true", init_src)
        self.assertNotIn("RenderFidelity", init_src)
        self.assertNotIn("InsertService", init_src)

        renderer_path = ROOT / "src/client/SakuraBlenderRenderer.client.luau"
        petals_path = ROOT / "src/client/SakuraFallingPetals.client.luau"
        self.assertTrue(renderer_path.is_file())
        self.assertTrue(petals_path.is_file())
        renderer_src = renderer_path.read_text(encoding="utf-8")
        petals_src = petals_path.read_text(encoding="utf-8")
        self.assertIn("DreamcoreLocalBlenderForest", renderer_src)
        self.assertIn("BlenderTreesRendered", renderer_src)
        self.assertIn("DreamcoreLocalFallingPetals", petals_src)
        self.assertIn("SakuraPetal3D", petals_src)

        proj_texts = [
            (ROOT / name).read_text(encoding="utf-8")
            for name in ("default.project.json", "bundled.project.json", "mobile-premium.project.json")
        ]
        self.assertEqual(len(set(proj_texts)), 1, "Rojo project files diverged")
        self.assertIn('"ReplicatedStorage"', proj_texts[0])
        self.assertIn('"src/shared"', proj_texts[0])
        self.assertNotIn("ServerStorage", proj_texts[0])


if __name__ == "__main__":
    unittest.main()
