pub const fps_target = 60; // Hz

pub const fullscreen = struct {
    pub const fbo_size_x_max = 8192;
    pub const fbo_size_y_max = 4096;
    pub const sampling_factor = 1.25;
};

const bfe = @import("../../bfe/bfe.zig");

pub const fnt = struct {
    pub const font_dir = bfe.cfg.bfe_dir ++ "./gfx/fonts/";
    /// Rasterise a loaded font if requested size
    /// is not yet rasterised
    pub const auto_rasterise = true;
    /// Automatically remove least used fonts if new
    /// fonts are rasterised and font_atlas_limit is
    /// reached
    pub const auto_remove = true;
    /// If auto_remove is enabled, remove only if idle time
    /// of least used font is above this limit, otherwise
    /// throw error. This is to handle situations, where
    /// all fonts are used in each frame, but the one drawn
    /// first is idling for the longest time and hence,
    /// would be removed.
    pub const auto_remove_idle_time = 1; // seconds
    /// Number of font atlasses to be kept in parallel
    pub const font_atlas_limit = 8;
};
