## Headless Octave demo of Why-So-Deep / MAQBOOL (RA-L 2022).
##
## Part A  checks the bundled results/*.dat (the authors' recall curves) against Table I of the
##         paper (512-D, Tokyo 24/7 and Pitts250k-test, Recall@1/5/10).
## Part B  runs the authors' m_model.m unchanged: it builds the probabilistic decision layer
##         (bootstrap-aggregated regression trees, DT-50 and DT-100) from the authors' own
##         TokyoTM-val ground-truth file post_computed_files/<net>_to_tokyoTM_<dim>_50_data.mat.
## Part C  applies the paper's re-ranking, eq. (12): d_new = |d_c - alpha*log(P_M)|, with the
##         authors' alpha (1.15 at 512-D, 0.31 at 4096-D, run_config.m) to the top-100 NetVLAD
##         candidates of the 250 TokyoTM-val queries in that file, and compares Recall@1/5/10
##         of NetVLAD and MAQBOOL: in-sample (models of Part B) and with a 2-fold split over
##         queries (models trained the same way on one half, tested on the other half).
##
## Environment: WSD_DATA (dir with post_computed_files/), WSD_OUT (dir for the models, default
## a new temporary dir), WSD_DIMS ["512 4096"], WSD_NETS ["tokyoTM"], WSD_SEED [42].
## Prints "[demo] RESULT: PASS|FAIL" and exits with 0|1.

1;

function v = env_or (name, default)
  v = getenv (name);
  if (isempty (v))
    v = default;
  endif
endfunction

function [HH, nq] = pdl_matrix (data)
  ## Same feature/label layout as m_model.m: [d_c, C_qc (11), M_j (10x10 row-major), Y]
  HH = zeros (numel (data), 113);
  for i = 1:numel (data)
    XX = reshape (data(i).X', 1, []);
    HH(i,:) = [double(data(i).pre) double(data(i).H) double(XX) double(data(i).Y)];
  endfor
  nq = numel (data) / 100;
endfunction

function mdls = train_like_m_model (GT)
  ## Identical calls to m_model.m, on a subset of the rows.
  Data = array2table (GT);
  mdls{1} = TreeBagger (50, Data, 'GT113', 'Method', 'regression', 'OOBPrediction', 'On');
  mdls{2} = TreeBagger (100, Data, 'GT113', 'Method', 'regression', 'OOBPrediction', 'On');
endfunction

function R = recalls (HH, P, alpha, queries, ns)
  ## R(:,1) NetVLAD, R(:,2) MAQBOOL DT-50, R(:,3) MAQBOOL DT-100; rows = ns, in %.
  R = zeros (numel (ns), 3);
  for q = queries(:)'
    rows = (q-1)*100 + (1:100);
    d = HH(rows,1);
    pos = HH(rows,end) == 2;
    for k = 1:3
      if (k == 1)
        s = d;
      else
        s = abs (d - alpha * log (P(rows,k-1)));
      endif
      [~, order] = sortrows (s);
      hit = cumsum (pos(order)) > 0;
      R(:,k) += hit(ns);
    endfor
  endfor
  R = 100 * R / numel (queries);
endfunction

function print_table (title_str, ns, R)
  printf ("  %s\n", title_str);
  printf ("    N     NetVLAD   MAQBOOL_DT50  MAQBOOL_DT100\n");
  for i = 1:numel (ns)
    printf ("    %-4d  %7.2f   %7.2f       %7.2f\n", ns(i), R(i,1), R(i,2), R(i,3));
  endfor
endfunction

pkg load datatypes statistics
warning ("off", "all");
repo = fileparts (fileparts (fileparts (mfilename ("fullpath"))));
addpath (repo);   # authors' m_model.m (not genpath: nothing else is needed)

data_dir = env_or ("WSD_DATA", "/opt/maqbool-data");
out_dir = getenv ("WSD_OUT");
if (isempty (out_dir))
  out_dir = tempname ();
endif
mkdir (out_dir);
dims = str2num (env_or ("WSD_DIMS", "512 4096"));
nets = strsplit (strtrim (env_or ("WSD_NETS", "tokyoTM")));
seed = str2double (env_or ("WSD_SEED", "42"));
ok = true;

## ---------------------------------------------------------------- Part A
printf ("[demo] Part A: bundled results/*.dat vs Table I (512-D, Recall@1/5/10)\n");
tab = {
  "vd16_tokyoTM_to_tokyo247_netvlad_512.dat",          "Tokyo 24/7  NetVLAD PCA white", [56.83 73.02 78.41];
  "vd16_tokyoTM_to_tokyo247_maqbool_DT_50_512.dat",    "Tokyo 24/7  MAQBOOL DT-50   ", [68.25 79.37 83.49];
  "vd16_tokyoTM_to_tokyo247_maqbool_DT_100_512.dat",   "Tokyo 24/7  MAQBOOL DT-100  ", [69.21 80.32 84.44];
  "vd16_pitts30k_to_pitts30k_netvlad_512.dat",         "Pitts250k   NetVLAD PCA white", [80.66 90.88 93.06];
  "vd16_pitts30k_to_pitts30k_maqbool_DT_50_512.dat",   "Pitts250k   MAQBOOL DT-50   ", [85.45 92.62 94.58];
  "vd16_pitts30k_to_pitts30k_maqbool_DT_100_512.dat",  "Pitts250k   MAQBOOL DT-100  ", [85.46 92.77 94.72]};
nmatch = 0;
ntot = 0;
for i = 1:rows (tab)
  D = dlmread (fullfile (repo, "results", tab{i,1}), " ");
  got = arrayfun (@(n) D(D(:,1) == n, 2), [1 5 10]);
  d = abs (got - tab{i,3});
  nmatch += sum (d <= 0.015);
  ntot += 3;
  printf ("  %s  dat: %6.3f %6.3f %6.3f   paper: %5.2f %5.2f %5.2f   max|diff| %.3f\n", ...
          tab{i,2}, got, tab{i,3}, max (d));
endfor
printf ("[demo] Part A: %d/%d numbers within 0.015 pp of Table I\n", nmatch, ntot);
ok = ok && (nmatch == ntot);

## ---------------------------------------------------------------- Parts B and C
ns = [1 5 10];
summary = {};
for ni = 1:numel (nets)
  for dim = dims
    job = sprintf ("vd16_%s_to_tokyoTM_%d_50", nets{ni}, dim);
    if (dim == 4096)
      alpha = 0.31;
    else
      alpha = 1.15;
    endif
    printf ("\n[demo] === %s (alpha = %.2f) ===\n", job, alpha);
    cfg.save_post_computed_mdl = fullfile (data_dir, "post_computed_files", [job "_data.mat"]);
    cfg.save_mdl = fullfile (out_dir, "models", [job "_mdls.mat"]);

    ## Part B: authors' m_model.m, unchanged
    rand ("seed", seed); rand ("state", seed); randn ("state", seed);
    t0 = tic ();
    S = load (cfg.save_post_computed_mdl, "data");
    [HH, nq] = pdl_matrix (S.data);
    X = HH(:,1:112);
    try
      m_model (cfg);
      M = load (cfg.save_mdl);
      mdls = M.mdls;
      printf ("[demo] Part B: m_model.m built and saved DT-50/DT-100 in %.0f s -> %s\n", toc (t0), cfg.save_mdl);
    catch err
      ## Octave 11 / statistics 2.1.4: both TreeBagger calls of m_model.m succeed, but its
      ## save(...,'mdls') fails because saving the object evaluates a dependent property
      ## (OOBPermutedPredictorDeltaError) that errors when OOBPredictorImportance is off.
      printf ("[demo] Part B: m_model.m trained DT-50/DT-100 (%.0f s) but its save() failed under Octave: %s\n", ...
              toc (t0), err.message);
      printf ("[demo] Part B: rebuilding the models in memory with the identical TreeBagger calls\n");
      rand ("seed", seed); rand ("state", seed); randn ("state", seed);
      t0 = tic ();
      mdls = train_like_m_model (HH(1:25000,:));
      printf ("[demo] Part B: rebuilt in %.0f s\n", toc (t0));
    end_try_catch
    P = [predict(mdls{1}, X) predict(mdls{2}, X)];
    Rin = recalls (HH, P, alpha, 1:nq, ns);
    print_table (sprintf ("in-sample (%d queries, models trained on all of them)", nq), ns, Rin);

    ## Part C: 2-fold split over queries (odd / even query index)
    Pcv = zeros (rows (HH), 2);
    folds = {1:2:nq, 2:2:nq};
    for f = 1:2
      test_q = folds{f};
      train_q = folds{3-f};
      tr = reshape ((train_q(:)' - 1) * 100 + (1:100)', [], 1);
      te = reshape ((test_q(:)' - 1) * 100 + (1:100)', [], 1);
      rand ("seed", seed + f); rand ("state", seed + f); randn ("state", seed + f);
      mf = train_like_m_model (HH(tr,:));
      Pcv(te,:) = [predict(mf{1}, X(te,:)) predict(mf{2}, X(te,:))];
    endfor
    Rcv = recalls (HH, Pcv, alpha, 1:nq, ns);
    print_table (sprintf ("2-fold held-out (%d queries, each predicted by the model of the other half)", nq), ns, Rcv);
    summary(end+1,:) = {job, Rin, Rcv};
  endfor
endfor

## ---------------------------------------------------------------- verdict
printf ("\n[demo] Summary (Recall@1, NetVLAD -> MAQBOOL DT-50 / DT-100):\n");
for i = 1:rows (summary)
  Rin = summary{i,2}; Rcv = summary{i,3};
  printf ("  %-30s in-sample %.2f -> %.2f / %.2f   held-out %.2f -> %.2f / %.2f\n", summary{i,1}, ...
          Rin(1,1), Rin(1,2), Rin(1,3), Rcv(1,1), Rcv(1,2), Rcv(1,3));
  ## Criterion (fixed before the first run): models built and, on held-out queries,
  ## MAQBOOL DT-100 Recall@1 >= NetVLAD Recall@1.
  ok = ok && (Rcv(1,3) >= Rcv(1,1));
endfor
if (ok)
  printf ("[demo] RESULT: PASS\n");
  exit (0);
else
  printf ("[demo] RESULT: FAIL\n");
  exit (1);
endif
