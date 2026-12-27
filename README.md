# Neko ABL simulation and post-processing workspace

This directory contains Neko case definitions, HPC submission scripts, diagnostic utilities, and legacy post-processing scripts for atmospheric boundary-layer (ABL) and LES studies. The files are organized as templates and research scripts: most paths, project accounts, executable names, and output locations are machine- or user-specific and must be reviewed before use.

## Contents

```text
tmp/
├── arrhenius/          # NVIDIA GH200 GPU environment and Slurm example
├── dardel/             # Dardel CPU/GPU Slurm examples
├── lumi/               # LUMI GPU Slurm example
├── neko_cases/         # Neko case and user-routine pairs
├── scripts/            # Current CSV cleaning and plotting utilities
└── old_scripts/        # Legacy Nek5000/Neko analysis and conversion scripts
```

## Neko case templates

The `neko_cases/` directory contains paired `.case` and `.f90` files:

- `neutral/` - neutral boundary-layer setup with a geostrophic wind, MOST wall model, Coriolis forcing, and a top sponge layer.
- `shear_convective/` - shear-driven convective boundary-layer setup with surface heat flux, buoyancy forcing, and temperature/TKE scalars.
- `stable/` - stably stratified setup with a time-dependent surface cooling function.

Each `.f90` file implements the corresponding Neko `user_t` routines, including initial conditions and, where needed, a time-dependent surface boundary condition or sponge initialization.

The case files enable plane-averaged statistics over `xy` through `fluid_stats`, `scalar_stats`, `fluid_sgs_stats`, and `scalar_sgs_stats` components. Repeated names in these JSON files are resolved by the `constants` section, for example:

- `stats_compute_frequency` / `compute_stats`
- `stats_output_frequency` / `output_stats`
- `stats_start_time` / `start_stats`

Typical Neko output names include:

- `fluid_stats0.csv`
- `scalar_stats_temperature0.csv`
- `fluid_sgs_stats0.csv`
- `scalar_sgs_stats_temperature0.csv`

Before running a case, update at least:

- `mesh_file`
- `output_directory`
- `end_time`
- `job_timelimit`
- statistics start, compute, and output frequencies
- machine-specific executable and mesh paths in the submission script

## HPC submission scripts

### Arrhenius

`arrhenius/run_Arrhenius.sh` is a two-node GPU Slurm template for an NVIDIA GH200 system.

`gpu_env_arrhenius.sh` loads the GPU build environment and sets OpenMP, CUDA visibility, huge-page, HDF5, and JSON-Fortran variables. A `.bashrc_arrhenius.sh` is included as an environment reference with useful project, module, and Neko build aliases.

Key requirements:

- One MPI task per GPU is used.
- `--ntasks-per-node` must equal `--gpus-per-node`.
- `OMP_NUM_THREADS` must not exceed `--cpus-per-task`.
- The executable, case file, mesh, output locations, and environment script paths must be adapted.
- The script sources `~/gpu_env.sh`; arrange for that file or replace the line with `gpu_env_arrhenius.sh`.


### LUMI

**(Almost-legacy: used much less than Arrhenius, might lag behind it)**

`lumi/run_LUMI.sh` is a large GPU run template for 12 nodes and eight GPUs per node. It:

- Sources `~/gpu_env.sh` (copy `gpu_env_lumi.sh` there), which loads the CPE, ROCm, JSON-fortran, and MPI environments.
- Checks rank-to-GPU balance.
- Binds ranks to cores or uses a node-count-dependent CPU-mask setting.
- Updates the case `output_directory`, `mesh_file`, and job time limit.
- Runs the executable through `select_gpu`.
- Moves output, cleans CSV files, and runs the `nekabl` post-processing if it is installed.

All scratch, project, executable, JSON-fortran, and cleaning-script paths in this template are site-specific.

### Dardel

**(Legacy, no longer maintained)**

`dardel/run_cpu.sh` is an eight-rank CPU/GPU example using the Cray environment and ROCm modules.

`dardel/run_gpu.sh` is a one-node GPU example. It enables GPU-aware MPI, sets Slurm CPU binding, creates log/output directories, runs `tiny_test.case`, and moves generated `*0.*` output into `output/`.

The scripts source `~/cpu_env.sh` and `~/gpu_env.sh`: copy `cpu_env_dardel.sh` and `gpu_env_dardel.sh` there.

Update the Slurm account, partition, modules, executable, case name, and Dardel/LUMI-specific module comments as needed.

## Submit a run

Use the template matching the target cluster, for example:

```bash
cd neko_cases/shear_convective
sbatch /path/to/dardel/run_gpu.sh
```

Run from a directory containing the matching executable and `.case` file. The case and executable names are hard-coded in the submission scripts and in several scripts under `old_scripts/`.

Monitor and cancel a job with standard Slurm commands:

```bash
squeue -u "$USER"
scancel <job-id>
tail -f logfiles/log.run_<case>
```

## Current utility scripts

### `scripts/clean_csv.sh`

Processes Neko CSV files and removes leading and trailing rows where selected columns are all zero.

```bash
./scripts/clean_csv.sh output/
./scripts/clean_csv.sh output/fluid_stats0.csv 3 4 5
```

The default selected columns are `3 4 5`. For a directory, the script processes every `*.csv` file directly in that directory.

### `scripts/check_hang.sh`

Checks that a running simulation is not hanging, from the time since the last write to its log. It also reports NaNs in the log. The run scripts start it in the background if `WATCH_SCRIPT` exists and is executable. It only warns in the job output, unless `--cancel` is added. It can also be run by hand:

```bash
./scripts/check_hang.sh path/to/log.run_<case>
./scripts/check_hang.sh --max-age 30 path/to/log.run_<case>   # minutes
```

### `scripts/parse_diag.py`

Parses wall-model diagnostics from a Neko log file, converts the records to an `xarray.Dataset`, writes `wall_model_diagnostics.nc`, and plots each time series.

The input and output paths are currently hard-coded near the end of the file. Python dependencies include `numpy`, `pandas`, `xarray`, and `matplotlib`.

### `scripts/plot.py`

Compares fluid, temperature, and passive-scalar statistics from two or more case directories. It expects `neko_utils` to provide `csv_to_xr()` and expects CSV statistics at paths such as `case_dir/fluid_stats0.csv`.

Case names and paths are configured in the `base_paths` and `case_dict` variables near the top of the script. Update those variables and set `savef`/`plot_sample_lines` before running.

## Legacy scripts

`old_scripts/` contains historical Nek5000 and Neko workflows that are mainly research examples rather than stable library APIs.

- `avg_win.py`, `comp.py`, `comp_same_lat.py`, `comp_with_howland.py` - compare and average simulations.
- `csv_to_xr.py` - convert Neko CSV statistics to `xarray`.
- `fld_to_netcdf.py` - convert Nek5000 field files.
- `spectra.py`, `wmles_diag.py` - spectral and wall-model diagnostics.
- `nek5000_sim_run.sh`, `change_res_nek5000.sh`, `WE_to_EW.sh` - legacy Nek5000 shell workflows.
- `nek5000_scripts_folder/` - field extraction, renaming, averaging, and post-processing scripts.

These scripts commonly contain absolute `/cfs/`, `/scratch/`, or `/nobackup/` paths and should be considered machine-specific. Review and parameterize paths before reuse.

## Expected workflow

1. Choose or copy a case from `neko_cases/`.
2. Compile a matching Neko executable with the appropriate CPU/GPU backend and user routine.
3. Provision the mesh and update the case and submission-script paths.
4. Submit the run with the matching Dardel, LUMI, or Arrhenius template.
5. Clean the resulting CSV output with `scripts/clean_csv.sh`.
6. Parse diagnostics or compare statistics using the scripts in `scripts/` or adapt a legacy script under `old_scripts/`.

## Notes

- The scripts in this directory mix Python, Bash, Slurm, Neko, and Nek5000 workflows.
- Some scripts reference packages or environments not listed here, including `neko_utils`, `nekabl`, `pymech`, `postcipes`, and `nektsrs`.
- Most scripts use absolute paths and local project IDs. Treat the repository as templates and examples rather than as a drop-in automated pipeline.
