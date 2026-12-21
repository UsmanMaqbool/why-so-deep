---
venue: RAL
year: 2022
repo: usmanmaqbool__why-so-deep
url: https://github.com/usmanmaqbool/why-so-deep
commit: 2b766c6
paper: "Why-So-Deep: Towards Boosting Previously Trained Models for Visual Place Recognition"
languages: MATLAB (run with GNU Octave 11)
ros: none
upstream_docker: none
replication_files: Dockerfile, docker/fetch_maqbool_data.sh, docker/demo/run_demo.m
base_image: gnuoctave/octave:11.1.0
gpu_required: "no"
data: downloaded authors' PDL ground-truth files post_computed_files/*_to_tokyoTM_*_data.mat (4 files, 33 MB, anonymous HKUST OneDrive link from the project page)
demo: Octave checks results/*.dat against Table I, runs the authors' m_model.m (TreeBagger DT-50/DT-100 PDL) on the TokyoTM-val ground truth and re-ranks its top-100 NetVLAD lists with eq. (12), in-sample and 2-fold held-out
run_command: docker build -t osrr/usmanmaqbool__why-so-deep:demo . && docker run --rm --cpus=3 -e NVIDIA_VISIBLE_DEVICES=void --name osrr_wsd osrr/usmanmaqbool__why-so-deep:demo
result: partial
result_detail: "Bundled results/*.dat equal Table I (18/18 within 0.01 pp); m_model.m trains DT-50/DT-100 under Octave (save() fails); TokyoTM-val held-out R@1 NetVLAD 95.6 -> MAQBOOL 96.4/96.0 (512-D), 97.2 -> 98.0/98.0 (4096-D), Pitts30k-net PDL data 91.6 -> 94.0/94.4 (512-D); Tokyo 24/7 and Pitts250k test not rerun (NetVLAD features link inaccessible, images on request)"
fixes: Octave Forge datatypes 1.6.3 + statistics 2.1.4 for array2table/TreeBagger; m_model.m save() of TreeBagger fails in Octave (dependent OOBPermutedPredictorDeltaError getter) so models are rebuilt in memory with identical calls; PDL files fetched from SharePoint REST with the anonymous share cookie; OpenBLAS threads limited to 3
image_size: 3.84 GB
build_minutes: 4
work_minutes: 120
date: "2026-12-21"
---

## Summary

Why-So-Deep (MAQBOOL) re-ranks the top-100 NetVLAD candidates of a query with a probabilistic decision layer (PDL): bootstrap-aggregated regression trees (MATLAB `TreeBagger`, 50 or 100 trees, "DT-50"/"DT-100") trained once on 250 TokyoTM-val queries, fed with NetVLAD distances and Edge-Boxes region distances, and applied through eq. (12), `d_new = |d_c - alpha log P_M|`.

The paper's evaluation (Table I, Fig. 5-7: Tokyo 24/7 and Pitts250k) cannot be rerun: it needs either the authors' NetVLAD feature files (the project-page link answers "Sorry, you cannot access this document") or the Tokyo 24/7 / Pittsburgh / TokyoTM images (request form only, not used). The region features also need MatConvNet with compiled MEX and the Edge Boxes toolbox, which were not built.

What does run, in GNU Octave 11 in Docker, on the authors' own files:

- **A.** The bundled `results/*.dat` curves equal Table I: 18/18 numbers within 0.01 pp.
- **B.** The authors' `m_model.m`, unchanged, trains DT-50 and DT-100 from the authors' TokyoTM-val PDL ground truth (`post_computed_files/vd16_tokyoTM_to_tokyoTM_{512,4096}_50_data.mat`). Its final `save()` fails under Octave, so the demo rebuilds the models in memory with the same `TreeBagger` calls.
- **C.** Eq. (12) re-ranking with the authors' alpha on those 250 top-100 lists. In-sample, MAQBOOL reaches the top-100 ceiling. With a 2-fold split over queries, R@1 goes from 95.6 to 96.4 (DT-50) / 96.0 (DT-100) at 512-D, and from 97.2 to 98.0 / 98.0 at 4096-D.

Result **partial**: the method's PDL and re-ranking ran on the authors' data and improve NetVLAD on held-out queries, but the paper's test-set numbers were not recomputed, only read back from the repository.

## Repository

- MATLAB, 13 `.m` files (1549 lines); evaluation code adapted from NetVLAD (`m_testFromFn.m`, `m_testCore.m`, `m_recallAtN.m`), the PDL trainer `m_model.m`, region features `m_estimate_box_features.m`, `m_net_box.m`, `m_computeRepresentation.m`, config `run_config.m`, driver `main.m`.
- `results/` holds 18 `.dat` Recall@N curves (N = 1..5, 10..100) for every net/test/dimension/method.
- Dependencies, cloned by hand per `docs/INSTALL.md`: NetVLAD + relja_matlab, MatConvNet (`vl_compilenn('enableGpu',true)`), Edge Boxes + Piotr's toolbox, the NetVLAD VGG-16 models. MATLAB 2019b with the Statistics Toolbox (`TreeBagger`, `array2table`).
- Precomputed files on the project page (https://usmanmaqbool.github.io/why-so-deep): "Download All Files" is an anonymous HKUST OneDrive folder `maqbool-data/` (193 MB at the top level, plus folders) with `models/` (4 MATLAB `TreeBagger` objects, ~40 MB each), `post_computed_files/` (4 PDL ground-truth `_data.mat`; per-query `P_M_j` for Tokyo 24/7, 315 files per config; Pitts30k folders), and `pre_computed_files/` (per-query region features). The second link, "NetVLAD features (dbFeatFn, qFeatFn)", is not accessible.
- No Dockerfile, no tests. HEAD 2b766c6 (2022-06-07).

## Steps

1. **Paper.** arXiv 2201.03212, extracted with `pdftotext`. Target: Table I (512-D, Tokyo 24/7 and Pitts250k-test, R@1/5/10). The PDL is trained on "about 250" TokyoTM-val images (paper Sec. III, eq. 11-12); alpha = 1.15 (512-D) and 0.31 (4096-D).
2. **Triage.** The method trains no neural network: NetVLAD weights are pretrained, and the only thing trained is a bagged regression-tree forest. The code is MATLAB, so GNU Octave is used.
3. **Data search.**
   - The "Download All Files" share opens anonymously: the redirect sets a guest `FedAuth` cookie, and SharePoint REST `GetFolderByServerRelativeUrl`/`GetFileByServerRelativeUrl(...)/$value` then list and download files.
   - The NetVLAD-features share returns "Sorry, you cannot access this document. Please contact the person who shared it with you."
   - Inspected with scipy: a Tokyo 24/7 `post_computed_files/<cfg>/<query>.mat` holds only `P_M_j` (100x2 predicted probabilities). A `pre_computed_files/<cfg>/<query>.mat` holds `q_bbox` (51x5), `db_bbox_file` (100x51x5) and `ds_all_file` (100x51x51). Neither contains the candidate IDs or the NetVLAD distances `d_c`, which eq. (12) and the recall need.
   - So no Tokyo 24/7 / Pitts250k recall can be computed without the features or the images. The PDL ground-truth files (`data`, 25000 entries with fields `pre` = `d_c`, `H` (1x11), `X` (10x10), `Y` in {1,2}; 250 queries x 100 candidates in NetVLAD order) are self-contained, so they are the only test of the method's mechanism on authors' data.
4. **Pass criterion**, written into this log before the first run:
   1. All 18 Table I numbers equal the bundled `.dat` within 0.015 pp.
   2. `m_model.m` runs unchanged under Octave and builds DT-50 / DT-100 for tokyoTM at 512-D and 4096-D.
   3. On held-out TokyoTM-val queries (2-fold split), MAQBOOL DT-100 R@1 >= NetVLAD R@1 for each dimension.

   Because the test sets cannot be rerun, the best possible outcome was set as partial.
5. **Image.**
   - `gnuoctave/octave:9.4.0` cannot install the current statistics package ("statistics needs octave >= 11.1.0"), so the image uses `gnuoctave/octave:11.1.0` with pinned `datatypes 1.6.3` and `statistics 2.1.4` from their GitHub releases (`TreeBagger`, `array2table` present).
   - `OMP_NUM_THREADS=OPENBLAS_NUM_THREADS=3`.
   - The build runs `docker/fetch_maqbool_data.sh`, which downloads the four `_data.mat` files and checks the MATLAB header.
   - Non-root user `wsd`. No compilation (no `make`), so the 3-job limit is trivially met. All runs used `--cpus=3 -e NVIDIA_VISIBLE_DEVICES=void`.
6. **First run** (512-D only). Part A gave 18/18. `m_model.m` trained both forests, then failed at its `save(m_config.save_mdl,'mdls')`:
   ```
   error: TreeBagger: out-of-bag permutations were not kept; fit with 'OOBPredictorImportance' set to 'on'.
       get.OOBPermutedPredictorDeltaError at line 452 column 7
       m_model at line 22 column 5
   ```
   Octave serialises the object by reading all its properties, including this dependent one, whose getter errors when `OOBPredictorImportance` is off (the default, which the authors use). This is an Octave statistics-package issue, not an error in `m_model.m` (MATLAB saves it).

   Fix, in the demo only: catch the error, report it, and rebuild the two forests in memory with the identical calls (`array2table(GT)`, `TreeBagger(50|100, Data, 'GT113', 'Method','regression','OOBPrediction','On')` on rows 1:25000). Criterion 2 is therefore met for building the models but not for saving them.
7. **Runs.** Run 1 (512-D, seed 42), run 2 (default: tokyoTM 512 + 4096, seed 42), run 3 (seed 7, nets tokyoTM and pitts30k, 512 + 4096). Each forest pair takes about 100 s to train on 3 CPUs.

## Result

Part A (run 2), bundled `.dat` vs Table I:

| Row (512-D) | .dat R@1 / R@5 / R@10 | Table I |
| --- | --- | --- |
| Tokyo 24/7 NetVLAD PCA white | 56.825 / 73.016 / 78.413 | 56.83 / 73.02 / 78.41 |
| Tokyo 24/7 MAQBOOL DT-50 | 68.254 / 79.365 / 83.492 | 68.25 / 79.37 / 83.49 |
| Tokyo 24/7 MAQBOOL DT-100 | 69.206 / 80.317 / 84.444 | 69.21 / 80.32 / 84.44 |
| Pitts250k NetVLAD PCA white | 80.652 / 90.882 / 93.056 | 80.66 / 90.88 / 93.06 |
| Pitts250k MAQBOOL DT-50 | 85.449 / 92.621 / 94.577 | 85.45 / 92.62 / 94.58 |
| Pitts250k MAQBOOL DT-100 | 85.457 / 92.766 / 94.722 | 85.46 / 92.77 / 94.72 |

The only rounding mismatch is Pitts NetVLAD R@1: 80.652 is printed as 80.66 in the paper (a difference of 0.008).

Parts B-C (run 2, seed 42; run 1 gave identical 512-D numbers), TokyoTM-val, 250 queries, recall within the top-100 NetVLAD list (ceiling 99.2 %, since 2 queries have no positive in the top 100):

| Config | Eval | NetVLAD R@1/5/10 | MAQBOOL DT-50 R@1/5/10 | MAQBOOL DT-100 R@1/5/10 |
| --- | --- | --- | --- | --- |
| tokyoTM net, 512-D, alpha 1.15 | in-sample | 95.6 / 97.6 / 98.0 | 99.2 / 99.2 / 99.2 | 99.2 / 99.2 / 99.2 |
| tokyoTM net, 512-D | 2-fold held-out | 95.6 / 97.6 / 98.0 | 96.4 / 98.8 / 98.8 | 96.0 / 98.8 / 98.8 |
| tokyoTM net, 4096-D, alpha 0.31 | in-sample | 97.2 / 98.4 / 98.4 | 98.8 / 98.8 / 99.2 | 98.8 / 98.8 / 99.2 |
| tokyoTM net, 4096-D | 2-fold held-out | 97.2 / 98.4 / 98.4 | 98.0 / 98.8 / 98.8 | 98.0 / 98.8 / 98.8 |

```
[demo] Summary (Recall@1, NetVLAD -> MAQBOOL DT-50 / DT-100):
  vd16_tokyoTM_to_tokyoTM_512_50 in-sample 95.60 -> 99.20 / 99.20   held-out 95.60 -> 96.40 / 96.00
  vd16_tokyoTM_to_tokyoTM_4096_50 in-sample 97.20 -> 98.80 / 98.80   held-out 97.20 -> 98.00 / 98.00
[demo] RESULT: PASS
```

Second run (run 3, `WSD_SEED=7`, both PDL source nets; the pitts30k files are the PDL data for the Pitts30k-NetVLAD rows of the paper):

| Config | NetVLAD R@1 | in-sample DT-50 / DT-100 | held-out DT-50 / DT-100 R@1 | held-out R@5 NetVLAD -> DT-50 / DT-100 |
| --- | --- | --- | --- | --- |
| tokyoTM net, 512-D | 95.6 | 98.8 / 98.8 | 96.4 / 96.0 | 97.6 -> 98.8 / 98.8 |
| tokyoTM net, 4096-D | 97.2 | 98.8 / 98.8 | 98.0 / 97.6 | 98.4 -> 98.8 / 98.4 |
| pitts30k net, 512-D | 91.6 | 98.4 / 98.4 | 94.0 / 94.4 | 94.8 -> 97.6 / 97.6 |
| pitts30k net, 4096-D | 94.0 | 99.2 / 99.2 | 96.4 / 95.6 | 97.2 -> 98.4 / 98.4 |

```
[demo] Summary (Recall@1, NetVLAD -> MAQBOOL DT-50 / DT-100):
  vd16_tokyoTM_to_tokyoTM_512_50 in-sample 95.60 -> 98.80 / 98.80   held-out 95.60 -> 96.40 / 96.00
  vd16_tokyoTM_to_tokyoTM_4096_50 in-sample 97.20 -> 98.80 / 98.80   held-out 97.20 -> 98.00 / 97.60
  vd16_pitts30k_to_tokyoTM_512_50 in-sample 91.60 -> 98.40 / 98.40   held-out 91.60 -> 94.00 / 94.40
  vd16_pitts30k_to_tokyoTM_4096_50 in-sample 94.00 -> 99.20 / 99.20   held-out 94.00 -> 96.40 / 95.60
[demo] RESULT: PASS
```

In all 8 held-out evaluations (2 seeds, 4 configurations), MAQBOOL R@1 is at least NetVLAD's, by +0.4 to +2.8 pp. Seed 42 and seed 7 agree on the tokyoTM 512-D held-out numbers; at 4096-D, DT-100 moves by one query (98.0 vs 97.6).

## How to reproduce

```
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/usmanmaqbool__why-so-deep.git
cd usmanmaqbool__why-so-deep
docker build -t osrr/usmanmaqbool__why-so-deep:demo .
docker run --rm --cpus=3 -e NVIDIA_VISIBLE_DEVICES=void --name osrr_wsd osrr/usmanmaqbool__why-so-deep:demo
# second seed, both PDL source nets (about 25 min):
docker run --rm --cpus=3 -e NVIDIA_VISIBLE_DEVICES=void -e WSD_SEED=7 -e WSD_NETS="tokyoTM pitts30k" --name osrr_wsd osrr/usmanmaqbool__why-so-deep:demo
```

The build downloads the four PDL ground-truth files (33 MB) from the authors' public OneDrive folder. To use a local copy, mount `<data>` (containing `post_computed_files/`) and set `-e WSD_DATA=<data>`.

## Limitations / notes

- **Paper's test not rerun.** Table I / Fig. 5-7 (Tokyo 24/7, Pitts250k) need the top-100 NetVLAD candidates and distances of each test query. Those come from the NetVLAD feature files (link inaccessible) or from the images plus MatConvNet inference (datasets on request only, not used). Part A only shows that the repository's result files equal the paper; it does not recompute them.
- **Region features not run.** Edge Boxes + NetVLAD on regions (`m_estimate_box_features.m`) needs images, MatConvNet with compiled MEX and the Edge Boxes toolbox; not attempted. The PDL inputs here are the authors' precomputed values.
- **Own evaluation protocol.** The paper trains the PDL on these 250 TokyoTM-val queries and tests on other datasets. Recall on the training queries is in-sample, so it reaches the top-100 ceiling. The 2-fold split is our own protocol, meant to show that the re-ranking helps on unseen queries. The gains are small (+0.8 / +0.4 pp R@1 at 512-D, +0.8 pp at 4096-D, i.e. 1-2 queries of 250) because NetVLAD is already at 95-97 % R@1 on these queries. Is this representative of the 11-12 pp Tokyo 24/7 gain at 512-D? Not established.
- **Octave substitute.** `TreeBagger` is the Octave statistics-package implementation, not MATLAB's; trees and predictions differ from the authors' MATLAB models. The authors' saved models (`models/*_mdls.mat`, MATLAB classdef objects) cannot be loaded in Octave, so they were not used.
- **`m_model.m` cannot save its models under Octave** (see Steps 6), so `main.m` would also fail at that point under Octave. MATLAB is not affected.
- The authors' own NetVLAD baseline of Table I is "PCA whitening" (not PCA-pw). MAQBOOL is compared with it, consistent with `main.m`.
- All containers ran with `--cpus=3`, CPU only (`NVIDIA_VISIBLE_DEVICES=void`); no build step compiles code.

## Reviewer note (2026-12-21)

Checked: runs 1-3 print `[demo] RESULT: PASS`; run 2 has `Part A: 18/18 numbers within 0.015 pp of Table I` and the 2-fold held-out TokyoTM R@1 lines 95.60 -> 96.40 / 96.00 (512-D) and 97.20 -> 98.00 / 98.00 (4096-D). The decision layer is a TreeBagger (decision-tree ensemble), not a neural network; no network is trained.

The result stays `partial`: Part A only reads the authors' bundled result files back, and the Table I evaluation (Tokyo 24/7, Pitts250k) was not recomputed because the NetVLAD features link is inaccessible and the images are request-only. The held-out protocol on TokyoTM-val (the paper's training set) is our own, not the paper's, and the gains are a few queries out of 250.
