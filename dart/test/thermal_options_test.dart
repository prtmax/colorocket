import 'dart:convert';

import 'package:colorocket/colorocket.dart';
import 'package:test/test.dart';

void main() {
  test('WASM JSON preserves calibration and partial C/M/Y overrides', () {
    const options = ThermalOptions(
      srcProfile: 's.icc',
      dstProfile: 'd.icc',
      lutFile: 'table.txt',
      intent: IccIntent.relativeColorimetric,
      blackPointCompensation: true,
      noPrecalc: false,
      blackMode: BlackMode.fold,
      blackWeight: [1, 1, 1],
      sharpenEnabled: true,
      sharpenAmount: 1.2,
      sharpenSigma: 1.2,
      sharpenRadius: 0,
      sharpenThreshold: 2,
      lutEnabled: true,
      channelOrder: [2, 1, 0],
      thermal: [
        ThermalChannelParams(
            enabled: false,
            mode: ThermalMode.additive,
            weight: 0.05,
            keepRatio: 0.4,
            up3: 0.4,
            up2: 2,
            up2s: 0.4,
            up1: 4,
            up1s: 0.6,
            cur: 0.8,
            dn: 0.1),
        ThermalChannelParams(mode: ThermalMode.relative),
        ThermalChannelParams(weight: 0.2),
      ],
    );
    expect(jsonDecode(jsonEncode(options.toWasmJson())), {
      'src_profile': 's.icc',
      'dst_profile': 'd.icc',
      'lut_file': 'table.txt',
      'intent': 1,
      'black_point_compensation': true,
      'no_precalc': false,
      'black_mode': 0,
      'black_weight': [1, 1, 1],
      'sharpen_enabled': true,
      'sharpen_amount': 1.2,
      'sharpen_sigma': 1.2,
      'sharpen_radius': 0,
      'sharpen_threshold': 2,
      'lut_enabled': true,
      'channel_order': [2, 1, 0],
      'thermal_enabled': [false, null, null],
      'thermal_mode': [0, 1, null],
      'thermal_weight': [0.05, null, 0.2],
      'thermal_keep_ratio': [0.4, null, null],
      'thermal_up3': [0.4, null, null],
      'thermal_up2': [2, null, null],
      'thermal_up2s': [0.4, null, null],
      'thermal_up1': [4, null, null],
      'thermal_up1s': [0.6, null, null],
      'thermal_cur': [0.8, null, null],
      'thermal_dn': [0.1, null, null],
    });
    expect(const ThermalOptions().toWasmJson(), isEmpty);
    expect(const ThermalOptions(thermal: []).toWasmJson, throwsArgumentError);
  });
}
