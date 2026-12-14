#include "colorocket/colorocket.h"

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int main(int argc, char **argv) {
    printf("colorocket v2.0 C SDK example — library version: %s\n", colorocket_version());

    /* 1. General Image & Geometry */
    const uint32_t gw = 16, gh = 8;
    uint8_t sample_rgb[16 * 8 * 3];
    uint8_t sample_rgba[16 * 8 * 4];
    for (uint32_t y = 0; y < gh; ++y) {
        for (uint32_t x = 0; x < gw; ++x) {
            size_t p = (size_t)(y * gw + x);
            sample_rgb[p * 3 + 0] = (uint8_t)((x * 17 + 10) & 0xFF);
            sample_rgb[p * 3 + 1] = (uint8_t)((y * 31 + 20) & 0xFF);
            sample_rgb[p * 3 + 2] = (uint8_t)(((x + y) * 19 + 30) & 0xFF);
            sample_rgba[p * 4 + 0] = sample_rgb[p * 3 + 0];
            sample_rgba[p * 4 + 1] = sample_rgb[p * 3 + 1];
            sample_rgba[p * 4 + 2] = sample_rgb[p * 3 + 2];
            sample_rgba[p * 4 + 3] = 255;
        }
    }

    uint8_t mono[16 * 8];
    int32_t rc = colorocket_img_rgb_to_mono_darkness(sample_rgb, gw, gh, mono, sizeof(mono));
    if (rc != COLOROCKET_OK) {
        fprintf(stderr, "colorocket_img_rgb_to_mono_darkness failed (rc=%d): %s\n",
                rc, colorocket_last_error());
        return 1;
    }

    colorocket_canvas_geometry_request req;
    memset(&req, 0, sizeof(req));
    req.paper_width_mm = 210.0;
    req.paper_height_mm = 297.0;
    req.dpi_x = 300;
    req.dpi_y = 300;
    req.nup = 2;
    colorocket_canvas_geometry geom;
    rc = colorocket_img_canvas_geometry(&req, &geom);
    if (rc != COLOROCKET_OK || geom.nup_slots != 2) {
        fprintf(stderr, "colorocket_img_canvas_geometry failed (rc=%d)\n", rc);
        return 1;
    }

    /* 2. Halftone + Bit Packing + T.82 (JBIG-1) & LZO1X roundtrip */
    uint8_t dithered[16 * 8];
    rc = colorocket_halftone_dither(COLOROCKET_DITHER_FLOYD_STEINBERG, mono, gw, gh, 1, 128,
                                  dithered, sizeof(dithered));
    if (rc != COLOROCKET_OK) {
        fprintf(stderr, "colorocket_halftone_dither failed (rc=%d): %s\n",
                rc, colorocket_last_error());
        return 1;
    }

    colorocket_packed_bit_plane plane;
    memset(&plane, 0, sizeof(plane));
    rc = colorocket_halftone_pack_bits_msb(dithered, gw, gh, 128, &plane);
    if (rc != COLOROCKET_OK) {
        fprintf(stderr, "colorocket_halftone_pack_bits_msb failed (rc=%d): %s\n",
                rc, colorocket_last_error());
        return 1;
    }

    colorocket_buffer jbig = {NULL, 0};
    rc = colorocket_codec_t82_encode_band(plane.packed_bits.data, plane.packed_bits.len,
                                        plane.aligned_width, plane.rows,
                                        COLOROCKET_T82_DEFAULT, &jbig);
    if (rc != COLOROCKET_OK || jbig.len == 0) {
        fprintf(stderr, "colorocket_codec_t82_encode_band failed (rc=%d): %s\n",
                rc, colorocket_last_error());
        colorocket_buffer_free(&plane.packed_bits);
        return 1;
    }

    uint8_t *decoded = (uint8_t *)malloc(plane.packed_bits.len);
    rc = colorocket_codec_t82_decode_band(jbig.data, jbig.len, plane.aligned_width, plane.rows,
                                        COLOROCKET_T82_DEFAULT, decoded, plane.packed_bits.len);
    if (rc != COLOROCKET_OK || memcmp(decoded, plane.packed_bits.data, plane.packed_bits.len) != 0) {
        fprintf(stderr, "T.82 decode mismatch (rc=%d)\n", rc);
        free(decoded);
        colorocket_buffer_free(&jbig);
        colorocket_buffer_free(&plane.packed_bits);
        return 1;
    }
    free(decoded);
    colorocket_buffer_free(&jbig);
    colorocket_buffer_free(&plane.packed_bits);

    colorocket_buffer lzo = {NULL, 0};
    rc = colorocket_codec_lzo1x_compress(sample_rgb, sizeof(sample_rgb), &lzo);
    if (rc != COLOROCKET_OK) {
        fprintf(stderr, "colorocket_codec_lzo1x_compress failed (rc=%d)\n", rc);
        return 1;
    }
    uint8_t lzo_out[sizeof(sample_rgb)];
    rc = colorocket_codec_lzo1x_decompress(lzo.data, lzo.len, sizeof(lzo_out), lzo_out, sizeof(lzo_out));
    colorocket_buffer_free(&lzo);
    if (rc != COLOROCKET_OK || memcmp(lzo_out, sample_rgb, sizeof(sample_rgb)) != 0) {
        fprintf(stderr, "LZO1X roundtrip mismatch (rc=%d)\n", rc);
        return 1;
    }

    /* 3. Sublimation YMC planes */
    uint8_t sy[16 * 8], sm[16 * 8], sc[16 * 8];
    rc = colorocket_sublim_encode_ymc(sample_rgba, gw, gh, sy, sm, sc, sizeof(sy));
    if (rc != COLOROCKET_OK) {
        fprintf(stderr, "colorocket_sublim_encode_ymc failed (rc=%d)\n", rc);
        return 1;
    }

    /* 4. Reverse CMY -> sRGB preview (1-CMY fallback when no ICC passed) */
    uint8_t prev_rgb[16 * 8 * 3];
    char prev_method[64];
    rc = colorocket_icc_cmy_to_srgb_preview(NULL, 0, sc, sm, sy, gw, gh,
                                          COLOROCKET_BACKEND_DEFAULT,
                                          prev_rgb, sizeof(prev_rgb),
                                          prev_method, sizeof(prev_method));
    if (rc != COLOROCKET_OK) {
        fprintf(stderr, "colorocket_icc_cmy_to_srgb_preview failed (rc=%d)\n", rc);
        return 1;
    }

    /* 5. Proprietary thermal rgb2cmy engine */
    colorocket_thermal_options opt;
    colorocket_thermal_options_init(&opt);
    if (argc > 1 && argv[1] && argv[1][0] != '\0') {
        opt.dst_profile = argv[1];
    }
    opt.fit_enabled = 0;
    opt.sharpen_enabled = 0;
    opt.lut_enabled = 0;
    for (int c = 0; c < 3; ++c) {
        opt.thermal[c].enabled = 0;
    }

    colorocket_thermal_engine *engine = NULL;
    rc = colorocket_thermal_create_with_backend(
        &opt, NULL, 0, NULL, 0, COLOROCKET_BACKEND_DEFAULT, &engine);
    if (rc != COLOROCKET_OK || !engine) {
        fprintf(stderr, "colorocket_thermal_create_with_backend failed (rc=%d): %s\n",
                rc, colorocket_last_error());
        return 1;
    }

    printf("engine: %s\n", colorocket_thermal_describe(engine));

    const int32_t in_w = 4;
    const int32_t in_h = 3;
    uint8_t rgb[4 * 3 * 3];
    for (int32_t y = 0; y < in_h; ++y) {
        for (int32_t x = 0; x < in_w; ++x) {
            size_t idx = (size_t)(y * in_w + x) * 3;
            rgb[idx + 0] = (uint8_t)(x * 60 + 20);
            rgb[idx + 1] = (uint8_t)(y * 80 + 10);
            rgb[idx + 2] = (uint8_t)((x + y) * 35);
        }
    }

    int32_t out_w = 0, out_h = 0;
    rc = colorocket_thermal_out_size(engine, in_w, in_h, &out_w, &out_h);
    if (rc != COLOROCKET_OK) {
        fprintf(stderr, "colorocket_thermal_out_size failed: %s\n", colorocket_last_error());
        colorocket_thermal_destroy(engine);
        return 1;
    }

    size_t out_bytes = (size_t)out_w * (size_t)out_h * 3;
    uint8_t *cmy_rgb = (uint8_t *)malloc(out_bytes);
    uint8_t *cmy_rgba = (uint8_t *)malloc(out_bytes);
    if (!cmy_rgb || !cmy_rgba) {
        free(cmy_rgb);
        free(cmy_rgba);
        colorocket_thermal_destroy(engine);
        return 1;
    }

    rc = colorocket_thermal_run(engine, rgb, in_w, in_h, cmy_rgb, out_bytes, &out_w, &out_h);
    if (rc != COLOROCKET_OK) {
        fprintf(stderr, "colorocket_thermal_run failed (rc=%d): %s\n", rc, colorocket_last_error());
        free(cmy_rgb);
        free(cmy_rgba);
        colorocket_thermal_destroy(engine);
        return 1;
    }

    const size_t stride = (size_t)in_w * 4 + 8;
    uint8_t *rgba = (uint8_t *)calloc((size_t)in_h, stride);
    for (int32_t y = 0; y < in_h; ++y) {
        for (int32_t x = 0; x < in_w; ++x) {
            size_t s = (size_t)(y * in_w + x) * 3;
            size_t d = (size_t)y * stride + (size_t)x * 4;
            rgba[d + 0] = rgb[s + 0];
            rgba[d + 1] = rgb[s + 1];
            rgba[d + 2] = rgb[s + 2];
            rgba[d + 3] = 255;
        }
    }

    rc = colorocket_thermal_run_ex(
        engine, rgba, in_w, in_h, stride, COLOROCKET_PIXEL_RGBA8,
        cmy_rgba, out_bytes, &out_w, &out_h);
    free(rgba);
    if (rc != COLOROCKET_OK || memcmp(cmy_rgb, cmy_rgba, out_bytes) != 0) {
        fprintf(stderr, "colorocket_thermal_run_ex failed or mismatched (rc=%d)\n", rc);
        free(cmy_rgb);
        free(cmy_rgba);
        colorocket_thermal_destroy(engine);
        return 1;
    }

    uint8_t thermal_prev[4 * 3 * 3];
    char thermal_method[64];
    rc = colorocket_thermal_preview(engine, cmy_rgb, out_w, out_h,
                                  thermal_prev, sizeof(thermal_prev),
                                  thermal_method, sizeof(thermal_method));
    if (rc != COLOROCKET_OK) {
        fprintf(stderr, "colorocket_thermal_preview failed (rc=%d)\n", rc);
        free(cmy_rgb);
        free(cmy_rgba);
        colorocket_thermal_destroy(engine);
        return 1;
    }

    uint8_t rotated[4 * 3 * 3];
    int32_t rw = 0, rh = 0;
    rc = colorocket_img_apply_orientation(rgb, in_w, in_h, 6, rotated, sizeof(rotated), &rw, &rh);
    if (rc != COLOROCKET_OK || rw != in_h || rh != in_w) {
        fprintf(stderr, "colorocket_img_apply_orientation failed (rc=%d, %dx%d)\n", rc, rw, rh);
        free(cmy_rgb);
        free(cmy_rgba);
        colorocket_thermal_destroy(engine);
        return 1;
    }

    printf("OK: v2.0 C ABI verified (geom=%dx%d, preview=%s, thermal=%dx%d [%s])\n",
           geom.page_width_px, geom.page_height_px, prev_method, out_w, out_h, thermal_method);

    free(cmy_rgb);
    free(cmy_rgba);
    colorocket_thermal_destroy(engine);
    return 0;
}
