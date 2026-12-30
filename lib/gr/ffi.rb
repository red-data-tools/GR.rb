# frozen_string_literal: true

require 'fiddle/import'

module GR
  # FFI Wrapper module for GR.
  # The functions for GR are listed here.
  # Add functions here when a new version of GR is released.
  module FFI
    extend Fiddle::Importer

    begin
      dlload GR.ffi_lib
    rescue LoadError
      raise LoadError, 'Could not find GR Framework'
    end

    extend GRCommons::TryExtern

    # Release result buffers allocated with malloc by GR. RubyInstaller and its
    # GR package use the same Windows C runtime.
    def self.free_buffer(pointer)
      @free_buffer ||= Fiddle::Function.new(
        Gem.win_platform? ? Fiddle::RUBY_FREE : handler.sym('free'),
        [Fiddle::TYPE_VOIDP], Fiddle::TYPE_VOID
      )
      @free_buffer.call(pointer)
    end

    # https://github.com/sciapp/gr/blob/master/lib/gr/gr.h
    # keep same order

    Vertex = struct [
      'double x',
      'double y'
    ]

    # Three-dimensional coordinate
    Point3d = struct [
      'double x',
      'double y',
      'double z'
    ]

    # Data point for `gr_volume_nogrid`
    DataPoint3d = struct [
      { pt: Point3d }, # Coordinates of data point
      'double data' # Intensity of data point
    ]

    # Provides optional extra data for `gr_volume_interp_gauss`
    Guess = struct [
      'double sqrt_det', # Square root of determinant of covariance matrix
      { gauss_sig_1: Point3d },
      { gauss_sig_2: Point3d },
      { gauss_sig_3: Point3d } # \f$\Sigma^{-\frac{1}{2}}\f$ encoded as three column vectors
    ]

    # Provides optional extra data for `gr_volume_interp_tri_linear`
    TriLinear = struct [
      'double grid_x_re', # Reciproke of interpolation kernel extent in x-directionGrid resolution in x direction
      'double grid_y_re', # Reciproke of interpolation kernel extent in y-directionGrid resolution in y direction
      'double grid_z_re' # Reciproke of interpolation kernel extent in z-directionGrid resolution in z direction
    ]

    CpuBasedVolume2Pass = struct [
      'double dmin',
      'double dmax',
      'int action',
      'cpubasedvolume_2pass_priv_t *priv'
    ]

    Hexbin2Pass = struct [
      'int nc',
      'int cntmax',
      'int action',
      'hexbin_2pass_priv_t *priv'
    ]

    Tick = struct [
      'double value',
      'int is_major'
    ]

    TickLabel = struct [
      'double tick',
      'char *label',
      'double width'
    ]

    Axis = struct [
      'char *spec',
      'double min_val', # min conflict with Enumerable min
      'double max_val', # max conflict with Enumerable max
      'double tick',
      'double org',
      'double position',
      'int major_count',
      'int num_ticks',
      'void *ticks',
      'double tick_size',
      'int num_tick_labels',
      'void *tick_labels',
      'double label_position',
      'int draw_axis_line',
      'int label_orientation'
    ]

    FormatReference = struct [
      'int scientific',
      'int decimal_digits'
    ]

    try_extern 'void gr_initgr(void)'
    try_extern 'int gr_debug(void)'
    try_extern 'void gr_opengks(void)'
    try_extern 'void gr_closegks(void)'
    try_extern 'void gr_inqdspsize(double *, double *, int *, int *)'
    try_extern 'void gr_openws(int, const char *, int)'
    try_extern 'void gr_closews(int)'
    try_extern 'void gr_activatews(int)'
    try_extern 'void gr_deactivatews(int)'
    try_extern 'void gr_configurews(void)'
    try_extern 'void gr_clearws(void)'
    try_extern 'void gr_updatews(void)'
    try_extern 'void gr_polyline(int, double *, double *)'
    try_extern 'void gr_polymarker(int, double *, double *)'
    try_extern 'void gr_text(double, double, const char *)'
    try_extern 'void gr_textx(double, double, const char *, int)'
    try_extern 'void gr_inqtext(double, double, const char *, double *, double *)'
    try_extern 'void gr_inqtextx(double, double, const char *, int, double *, double *)'
    try_extern 'void gr_fillarea(int, double *, double *)'
    try_extern 'void gr_cellarray(double, double, double, double,' \
               ' int, int, int, int, int, int, int *)'
    try_extern 'void gr_nonuniformcellarray(double *, double *,' \
               ' int, int, int, int, int, int, int *)'
    try_extern 'void gr_polarcellarray(double, double, double, double, double, double,' \
               ' int, int, int, int, int, int, int *)'
    try_extern 'void gr_nonuniformpolarcellarray(double, double, double *, double *,' \
               ' int, int, int, int, int, int, int *)'
    try_extern 'void gr_gdp(int, double *, double *, int, int, int *)'
    try_extern 'void gr_spline(int, double *, double *, int, int)'
    try_extern 'void gr_gridit(int, double *, double *, double *, int, int,' \
               ' double *, double *, double *)'
    try_extern 'void gr_setlinetype(int)'
    try_extern 'void gr_inqlinetype(int *)'
    try_extern 'void gr_setlinewidth(double)'
    try_extern 'void gr_inqlinewidth(double *)'
    try_extern 'void gr_setlinecolorind(int)'
    try_extern 'void gr_inqlinecolorind(int *)'
    try_extern 'void gr_setmarkertype(int)'
    try_extern 'void gr_inqmarkertype(int *)'
    try_extern 'void gr_setmarkersize(double)'
    try_extern 'void gr_inqmarkersize(double *)'
    try_extern 'void gr_setmarkercolorind(int)'
    try_extern 'void gr_inqmarkercolorind(int *)'
    try_extern 'void gr_settextfontprec(int, int)'
    try_extern 'void gr_setcharexpan(double)'
    try_extern 'void gr_setcharspace(double)'
    try_extern 'void gr_settextcolorind(int)'
    try_extern 'void gr_inqtextcolorind(int *)'
    try_extern 'void gr_setcharheight(double)'
    try_extern 'void gr_setwscharheight(double chh, double height)'
    try_extern 'void gr_inqcharheight(double *)'
    try_extern 'void gr_setcharup(double, double)'
    try_extern 'void gr_settextpath(int)'
    try_extern 'void gr_settextalign(int, int)'
    try_extern 'void gr_setfillintstyle(int)'
    try_extern 'void gr_inqfillintstyle(int *)'
    try_extern 'void gr_setfillstyle(int)'
    try_extern 'void gr_inqfillstyle(int *)'
    try_extern 'void gr_setfillcolorind(int)'
    try_extern 'void gr_inqfillcolorind(int *)'
    try_extern 'void gr_setnominalsize(double)'
    try_extern 'void gr_inqnominalsize(double *)'
    try_extern 'void gr_setcolorrep(int, double, double, double)'
    try_extern 'void gr_setwindow(double, double, double, double)'
    try_extern 'void gr_inqwindow(double *, double *, double *, double *)'
    try_extern 'void gr_setviewport(double, double, double, double)'
    try_extern 'void gr_inqviewport(double *, double *, double *, double *)'
    try_extern 'void gr_selntran(int)'
    try_extern 'void gr_setclip(int)'
    try_extern 'void gr_setwswindow(double, double, double, double)'
    try_extern 'void gr_setwsviewport(double, double, double, double)'
    try_extern 'void gr_createseg(int)'
    try_extern 'void gr_copysegws(int)'
    try_extern 'void gr_redrawsegws(void)'
    try_extern 'void gr_setsegtran(int, double, double, double, double, double, double, double)'
    try_extern 'void gr_closeseg(void)'
    try_extern 'void gr_samplelocator(double *, double *, int *)'
    try_extern 'void gr_emergencyclosegks(void)'
    try_extern 'void gr_updategks(void)'
    try_extern 'int gr_setspace(double, double, int, int)'
    try_extern 'void gr_inqspace(double *, double *, int *, int *)'
    try_extern 'int gr_setscale(int)'
    try_extern 'void gr_inqscale(int *)'
    try_extern 'int gr_textext(double, double, const char *)'
    try_extern 'void gr_inqtextext(double, double, const char *, double *, double *)'
    try_extern 'void gr_setscientificformat(int)'
    try_extern 'void gr_axes(double, double, double, double, int, int, double)'
    try_extern 'void gr_axeslbl(double, double, double, double, int, int, double,' \
               ' void (*)(double, double, const char *, double),' \
               ' void (*)(double, double, const char *, double))'
    try_extern 'void gr_axis(const char *, axis_t *)'
    try_extern 'void gr_drawaxis(axis_t *)'
    try_extern 'void gr_drawaxes(axis_t *, axis_t *, int)'
    try_extern 'void gr_freeaxis(axis_t *)'
    try_extern 'void gr_grid(double, double, double, double, int, int)'
    try_extern 'void gr_grid3d(double, double, double, double, double, double, int, int, int)'
    try_extern 'void gr_verrorbars(int, double *, double *, double *, double *)'
    try_extern 'void gr_herrorbars(int, double *, double *, double *, double *)'
    try_extern 'void gr_polyline3d(int, double *, double *, double *)'
    try_extern 'void gr_polymarker3d(int, double *, double *, double *)'
    try_extern 'void gr_axes3d(double, double, double, double, double, double, int, int, int, double)'
    try_extern 'void gr_titles3d(const char *, const char *, const char *)'
    try_extern 'void gr_settitles3d(const char *, const char *, const char *)'
    try_extern 'void gr_surface(int, int, double *, double *, double *, int)'
    try_extern 'void gr_contour(int, int, int, double *, double *, double *, double *, int)'
    try_extern 'void gr_contourf(int, int, int, double *, double *, double *, double *, int)'
    try_extern 'void gr_tricontour(int, double *, double *, double *, int, double *)'
    try_extern 'int gr_hexbin(int, double *, double *, int)'
    try_extern 'const hexbin_2pass_t *gr_hexbin_2pass(int, double *, double *, int, const hexbin_2pass_t *)'
    try_extern 'void gr_setcolormap(int)'
    try_extern 'void gr_inqcolormap(int *)'
    try_extern 'void gr_setcolormapfromrgb(int n, double *r, double *g, double *b, double *x)'
    try_extern 'void gr_inqcolormapinds(int *, int *)'
    try_extern 'void gr_colorbar(void)'
    try_extern 'void gr_inqcolor(int, int *)'
    try_extern 'int gr_inqcolorfromrgb(double, double, double)'
    try_extern 'int gr_inqnearestcolorfromrgb(double, double, double, int, int, double, double *)'
    try_extern 'void gr_hsvtorgb(double h, double s, double v, double *r, double *g, double *b)'
    try_extern 'double gr_tick(double, double)'
    try_extern 'int gr_validaterange(double, double)'
    try_extern 'void gr_adjustlimits(double *, double *)'
    try_extern 'void gr_adjustrange(double *, double *)'
    try_extern 'void gr_beginprint(const char *)'
    try_extern 'void gr_beginprintext(const char *, const char *, const char *, const char *)'
    try_extern 'void gr_endprint(void)'
    try_extern 'void gr_ndctowc(double *, double *)'
    try_extern 'void gr_wctondc(double *, double *)'
    try_extern 'void gr_wc3towc(double *, double *, double *)'
    try_extern 'void gr_drawrect(double, double, double, double)'
    try_extern 'void gr_fillrect(double, double, double, double)'
    try_extern 'void gr_drawarc(double, double, double, double, double, double)'
    try_extern 'void gr_fillarc(double, double, double, double, double, double)'
    try_extern 'void gr_drawpath(int, vertex_t *, unsigned char *, int)'
    try_extern 'void gr_setarrowstyle(int)'
    try_extern 'void gr_setarrowsize(double)'
    try_extern 'void gr_drawarrow(double, double, double, double)'
    try_extern 'int gr_readimage(const char *, int *, int *, int **)'
    try_extern 'void gr_drawimage(double, double, double, double, int, int, int *, int)'
    try_extern 'int gr_importgraphics(const char *)'
    try_extern 'void gr_setshadow(double, double, double)'
    try_extern 'void gr_settransparency(double)'
    try_extern 'void gr_inqtransparency(double *)'
    try_extern 'void gr_setcoordxform(double[3][2])'
    try_extern 'void gr_begingraphics(const char *)'
    try_extern 'void gr_endgraphics(void)'
    try_extern 'char *gr_getgraphics(void)'
    try_extern 'int gr_drawgraphics(const char *)'
    try_extern 'int gr_startlistener(void)'
    try_extern 'int gr_inqgrplotport(void)'
    try_extern 'int gr_setgrplotport(int)'
    try_extern 'void gr_mathtex(double, double, const char *)'
    try_extern 'void gr_inqmathtex(double, double, const char *, double *, double *)'
    try_extern 'void gr_mathtex3d(double, double, double, const char *, int)'
    try_extern 'void gr_inqmathtex3d(double, double, double, const char *, int, double *, double *, double *, double *)'
    try_extern 'void gr_beginselection(int, int)'
    try_extern 'void gr_endselection(void)'
    try_extern 'void gr_setbboxcallback(int, void (*)(int, double, double, double, double),' \
               ' void (*)(unsigned int, unsigned int, unsigned int *))'
    try_extern 'void gr_cancelbboxcallback(void)'
    try_extern 'void gr_beginpartial(int, void (*)(int, unsigned int, unsigned int,' \
               ' unsigned int, unsigned int, unsigned int *))'
    try_extern 'void gr_endpartial(int)'
    try_extern 'void gr_moveselection(double, double)'
    try_extern 'void gr_resizeselection(int, double, double)'
    try_extern 'void gr_inqbbox(double *, double *, double *, double *)'
    try_extern 'void gr_setbackground(double, double, double, double)'
    try_extern 'void gr_clearbackground(void)'
    try_extern 'double gr_precision(void)'
    try_extern 'int gr_text_maxsize(void)'
    try_extern 'void gr_setregenflags(int)'
    try_extern 'int gr_inqregenflags(void)'
    try_extern 'void gr_savestate(void)'
    try_extern 'void gr_restorestate(void)'
    try_extern 'void gr_savecontext(int)'
    try_extern 'void gr_selectcontext(int)'
    try_extern 'void gr_destroycontext(int)'
    try_extern 'void gr_unselectcontext(void)'
    try_extern 'int gr_uselinespec(const char *)'
    try_extern 'void gr_delaunay(int, const double *, const double *, int *, int **)'
    try_extern 'void gr_reducepoints(int, const double *, const double *, int, double *, double *)'
    try_extern 'void gr_trisurface(int, double *, double *, double *)'
    try_extern 'void gr_gradient(int, int, double *, double *, double *, double *, double *)'
    try_extern 'void gr_quiver(int, int, double *, double *, double *, double *, int)'
    typealias 'interp2_method_t', 'int'
    try_extern 'void gr_interp2(int nx, int ny, const double *x, const double *y, const double *z,' \
               ' int nxq, int nyq, const double *xq, const double *yq, double *zq,' \
               ' interp2_method_t method, double extrapval)'
    try_extern 'const char *gr_version(void)'
    try_extern 'void gr_shade(int, double *, double *, int, int, double *, int, int, int *)'
    try_extern 'void gr_shadepoints(int, double *, double *, int, int, int)'
    try_extern 'void gr_shadelines(int, double *, double *, int, int, int)'
    try_extern 'void gr_panzoom(double, double, double, double, double *, double *, double *, double *)'
    try_extern 'int gr_findboundary(int, double *, double *, double, double (*)(double, double), int, int *)'
    try_extern 'void gr_setresamplemethod(unsigned int)'
    try_extern 'void gr_inqresamplemethod(unsigned int *)'
    try_extern 'void gr_path(int, double *, double *, const char *)'
    try_extern 'void gr_setborderwidth(double)'
    try_extern 'void gr_inqborderwidth(double *)'
    try_extern 'void gr_setbordercolorind(int)'
    try_extern 'void gr_inqbordercolorind(int *)'
    try_extern 'void gr_selectclipxform(int)'
    try_extern 'void gr_inqclipxform(int *)'
    try_extern 'void gr_inqclip(int *, double *)'
    try_extern 'void gr_setprojectiontype(int)'
    try_extern 'void gr_inqprojectiontype(int *)'
    try_extern 'void gr_setperspectiveprojection(double, double, double)'
    try_extern 'void gr_inqperspectiveprojection(double *, double *, double *)'
    try_extern 'void gr_settransformationparameters(double, double, double,' \
               ' double, double, double, double, double, double)'
    try_extern 'void gr_inqtransformationparameters(double *, double *, double *,' \
               ' double *, double *, double *, double *, double *, double *)'
    try_extern 'void gr_setorthographicprojection(double, double, double, double, double, double)'
    try_extern 'void gr_inqorthographicprojection(double *, double *, double *, double *, double *, double *)'
    try_extern 'void gr_camerainteraction(double, double, double, double)'
    try_extern 'void gr_setwindow3d(double, double, double, double, double, double)'
    try_extern 'void gr_inqwindow3d(double *, double *, double *, double *, double *, double *)'
    try_extern 'void gr_setscalefactors3d(double, double, double)'
    try_extern 'void gr_inqscalefactors3d(double *, double *, double *)'
    try_extern 'void gr_setspace3d(double, double, double, double)'
    try_extern 'void gr_inqspace3d(int *, double *, double *, double *, double *)'
    try_extern 'void gr_text3d(double, double, double, const char *, int axis)'
    try_extern 'void gr_inqtext3d(double, double, double, const char *, int axis, double *, double *)'
    try_extern 'void gr_settextencoding(int)'
    try_extern 'void gr_inqtextencoding(int *)'
    try_extern 'void gr_loadfont(const char *, int *)'
    try_extern 'void gr_setcallback(char *(*)(const char *))'
    try_extern 'void gr_setthreadnumber(int)'
    try_extern 'void gr_setpicturesizeforvolume(int, int)'
    try_extern 'void gr_setvolumebordercalculation(int)'
    try_extern 'void gr_setapproximativecalculation(int)'
    try_extern 'void gr_inqvolumeflags(int *, int *, int *, int *, int *)'
    try_extern 'void gr_cpubasedvolume(int, int, int, double *, int, double *, double *, double *, double *)'
    try_extern 'const cpubasedvolume_2pass_t *gr_cpubasedvolume_2pass(int, int, int, double *, int, double *, double *, double *, double *, const cpubasedvolume_2pass_t *)'
    try_extern 'void gr_inqvpsize(int *, int *, double *)'
    try_extern 'void gr_polygonmesh3d(int, const double *, const double *, const double *, int, const int *, const int *)'
    # FIXME:
    # typedef double (*kernel_f)(const data_point3d_t *, const void *, const point3d_t *, const point3d_t *);
    # typedef double (*radius_f)(const data_point3d_t *, const void *);
    typealias 'kernel_f', 'void*'
    typealias 'radius_f', 'void*'
    try_extern 'void gr_volume_nogrid(unsigned long, const data_point3d_t *, const void *, int, kernel_f, double *, double *, double, radius_f)'
    try_extern 'void gr_volume_interp_tri_linear_init(double, double, double)'
    try_extern 'void gr_volume_interp_gauss_init(double, double *)'
    try_extern 'double gr_volume_interp_tri_linear(const data_point3d_t *, const void *, const point3d_t *, const point3d_t *)'
    try_extern 'double gr_volume_interp_gauss(const data_point3d_t *, const void *, const point3d_t *, const point3d_t *)'
    try_extern 'void gr_setmathfont(int font)'
    try_extern 'void gr_inqmathfont(int *font)'
    try_extern 'void gr_setclipregion(int region)'
    try_extern 'void gr_inqclipregion(int *region)'
    try_extern 'void gr_setclipsector(double start_angle, double end_angle)'
    try_extern 'void gr_inqclipsector(double *start_angle, double *end_angle)'
    try_extern 'void gr_settextoffset(double xoff, double yoff)'
    try_extern 'char *gr_ftoa(char *string, double value, format_reference_t *reference)'
    try_extern 'void gr_getformat(format_reference_t *result, double origin, double min, double max, double tick_width, int major)'
    try_extern 'void gr_setcolorlimits(double, double)'
    try_extern 'void gr_inqcolorlimits(double *, double *)'
    try_extern 'void gr_setmetadata(const char *)'
    try_extern 'char *gr_getmetadata(const char *)'
    typealias 'FILE', 'void'
    try_extern 'char *gr_getmetadatafromstream(FILE *fp)'
  end
end
