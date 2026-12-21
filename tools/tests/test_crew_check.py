"""crew-check must ignore Godot's exit-time leak noise but still fail on real errors."""
from __future__ import annotations

import importlib.machinery
import importlib.util
import unittest
from pathlib import Path

PATH = Path(__file__).resolve().parent.parent / "crew-check"
_loader = importlib.machinery.SourceFileLoader("crew_check", str(PATH))
_spec = importlib.util.spec_from_loader("crew_check", _loader)
cc = importlib.util.module_from_spec(_spec)
_loader.exec_module(cc)

LEAKS = """ERROR: Pages in use exist at exit in PagedAllocator: N33RendererSceneRenderImplementation22RenderForwardClustered32GeometryInstanceForwardClusteredE
ERROR: 3 shaders of type SceneForwardClusteredShaderRD were never freed
ERROR: 1 shader of type SceneForwardClusteredShaderRD was never freed
ERROR: 1 RID allocations of type 'N10RendererRD11MeshStorage4MeshE' were leaked at exit.
ERROR: 4 RID allocations of type 'N10RendererRD14TextureStorage7TextureE' were leaked at exit."""


class CrewCheckTest(unittest.TestCase):
    def test_exit_leaks_ignored(self) -> None:
        self.assertEqual(cc.real_errors(LEAKS), [])

    def test_real_errors_still_reported(self) -> None:
        out = LEAKS + "\nSCRIPT ERROR: Parse Error: foo\nERROR: Cannot open file 'res://x.glb'\nERROR: Condition \"x\" is true."
        errs = cc.real_errors(out)
        self.assertEqual(len(errs), 3)
        self.assertTrue(errs[0].startswith("SCRIPT ERROR"))

    def test_leak_wording_must_match_exactly(self) -> None:
        self.assertEqual(len(cc.real_errors("ERROR: Failed to load resource at exit")), 1)
        self.assertEqual(len(cc.real_errors("ERROR: RID allocations of type 'X' were leaked at exit.")), 1)   # no count: not the engine shape


if __name__ == "__main__":
    unittest.main()
