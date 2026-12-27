#!/bin/bash -l                                                                                                                   
#SBATCH -J neko_tiny_test_GPU                                                                                       
# The partition (Dardel: gpu  LUMI: dev-g for tests and standard-g or small-g for the real runs)                                                                                                                             
#SBATCH -p gpu                                                                                                                          
# 1 hour wall-clock time will be given to this job                                                                  
#SBATCH -t 0-00:05:00                                                                                                                         
#SBATCH --nodes=1                                                                                                                       
#SBATCH --ntasks-per-node=8                                                                                                             
# Keep these two options are they are:
#SBATCH --gpus-per-task=1                                                                                                                   
#SBATCH --gpu-bind=closest            
# Number of requested CPU cores:
#SBATCH -c 8            
# Project name (Dardel: naiss2025-1-5 or 2025-3-39  LUMI: project_465002526)
#SBATCH -A naiss2025-1-5

# LUMI:
# ml CrayEnv cpe/23.09 craype-accel-amd-gfx90a rocm

casename="tiny_test"
CASE_DIR="${SLURM_SUBMIT_DIR}"
CASE_FILE="${casename}.case"
NEKO_EXEC="neko"                         # in the submit directory

MESH_FILE=""                             # leave empty to keep the mesh set in the case file
OUTPUT_DIR="${CASE_DIR}/output/"
LOG_DIR="${CASE_DIR}/logfiles/"
LOG_FILE="${LOG_DIR}/log.run_${casename}_${SLURM_JOB_ID}"
ENV_FILE="${HOME}/gpu_env.sh"            # copy of gpu_env_dardel.sh
CLEAN_SCRIPT="${HOME}/scripts/clean_csv.sh"
WATCH_SCRIPT="${HOME}/scripts/check_hang.sh"

SBATCH_TIME=$(grep -m1 "^#SBATCH -t " "$0" | awk '{print $3}')

echo "Running Neko with the following settings:"
echo "  Job Name: $SLURM_JOB_NAME"
echo "  Account: $SLURM_JOB_ACCOUNT"
echo "  Time Limit: $SBATCH_TIME"
echo "  Partition: $SLURM_JOB_PARTITION"
echo "  Nodes: $SLURM_NNODES"
echo "  Tasks per Node: $SLURM_NTASKS_PER_NODE"
echo "  GPUs per Task: $SLURM_GPUS_PER_TASK"
echo "  CPUs per Task: $SLURM_CPUS_PER_TASK"
echo "  "
echo "  Case File: $CASE_FILE"
echo "  Neko Executable: $NEKO_EXEC"
echo "  Output Directory: $OUTPUT_DIR"

mkdir -p "${LOG_DIR}" "${OUTPUT_DIR}"

# Modules and variables: must match the environment the executable was built with
if [ ! -f "$ENV_FILE" ]; then
    echo "Error: environment file not found: $ENV_FILE"
    exit 1
fi
source "$ENV_FILE"
# export OMP_NUM_THREADS=1
export SRUN_CPUS_PER_TASK=${SLURM_CPUS_PER_TASK}
ml list 2>&1   # log the loaded modules

# Update the case file (run script is the master)
sed -i "s|\"output_directory\":.*|\"output_directory\": \"$OUTPUT_DIR\",|g" "$CASE_FILE"
sed -i "s|\"job_timelimit\":.*|\"job_timelimit\": \"$SBATCH_TIME\",|g" "$CASE_FILE"
if [ -n "$MESH_FILE" ]; then
    sed -i "s|\"mesh_file\":.*|\"mesh_file\": \"$MESH_FILE\",|g" "$CASE_FILE"
fi

# Check in the background that the log keeps being written (warns in the job output)
if [ -x "$WATCH_SCRIPT" ]; then
    "$WATCH_SCRIPT" --watch "$LOG_FILE" &
    WATCH_PID=$!
fi

# Run and log the case
srun -u ./${NEKO_EXEC} ${CASE_FILE} > "${LOG_FILE}" 2>&1

# Clean after the run
[ -n "$WATCH_PID" ] && kill "$WATCH_PID" 2>/dev/null
mv *0.* "${OUTPUT_DIR}"
if [ -n "$CLEAN_SCRIPT" ] && [ -x "$CLEAN_SCRIPT" ]; then
    "$CLEAN_SCRIPT" "${OUTPUT_DIR}"
fi

# Run postprocessing script, if nekabl is installed
if command -v nekabl-summary > /dev/null; then
    nekabl-summary "${CASE_DIR}" --log "${LOG_FILE}"     # text summary of the PP (case, log, files, u*, L, zi ...)
    nekabl-explore "${CASE_DIR}"                         # ~30 figures + summary.txt in ./nekabl_figures
fi
