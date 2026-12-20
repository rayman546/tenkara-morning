"""part-crafter: multi-part 3D prop assembly crew tool (CPU + headless Blender 5.3)."""

from .spec import (
    ANCHORS,
    MAX_BYTES,
    PRIMITIVES,
    TRI_BUDGET,
    aabb_distance,
    build_provenance,
    glb_tris,
    load_and_validate,
    resolve_part_path,
    sha256_file,
    topo_order,
    validate_spec,
)

__all__ = [
    "ANCHORS",
    "MAX_BYTES",
    "PRIMITIVES",
    "TRI_BUDGET",
    "aabb_distance",
    "build_provenance",
    "glb_tris",
    "load_and_validate",
    "resolve_part_path",
    "sha256_file",
    "topo_order",
    "validate_spec",
]
