#!/bin/bash -l
#SBATCH --job-name=test_00
#SBATCH --account=project_465002526
#SBATCH --time=0-20:17:00              
#SBATCH --partition=standard-g
#SBATCH --nodes=12              # n. of nodes = ntasks/8. Modify only this for bigger runs
#SBATCH --ntasks-per-node=8    # don't change this, it must be == to --gpus-per-node
#SBATCH --gpus-per-node=8      # don't change this, it must be == to --ntasks-per-node  
#SBATCH --cpus-per-task=7      # n. of processessors per task. Don't change this, it must be >= OMP_NUM_THREADS        

casename="lat15_deg00_"
mesh="n80"
CASE_DIR="/scratch/project_465002526/lorenzol/coriolis"
CASE_FILE="${casename}.case"
NEKO_EXEC="neko_${casename}"             # user executable built with makeneko, in the submit directory

MESH_FILE="/scratch/project_465002526/lorenzol/meshes/${mesh}.nmsh"
OUTPUT_DIR="${CASE_DIR}/${mesh}/${casename}/"
LOG_DIR="${CASE_DIR}/${mesh}/logfiles/"
LOG_FILE="${LOG_DIR}/log.run_${casename}"
ENV_FILE="${HOME}/gpu_env.sh"            # copy of gpu_env_lumi.sh
CLEAN_SCRIPT="/users/lorenzol/scripts/clean_csv.sh"
WATCH_SCRIPT="/users/lorenzol/scripts/check_hang.sh"

SBATCH_TIME=$(grep -m1 "^#SBATCH --time=" "$0" | cut -d'=' -f2 | awk '{print $1}')

echo "Running Neko with the following settings:"
echo "  Job Name: $SLURM_JOB_NAME"
echo "  Account: $SLURM_JOB_ACCOUNT"
echo "  Time Limit: $SBATCH_TIME"
echo "  Partition: $SLURM_JOB_PARTITION"
echo "  Nodes: $SLURM_NNODES"
echo "  Tasks per Node: $SLURM_NTASKS_PER_NODE"
echo "  GPUs per Node: $SLURM_GPUS_PER_NODE"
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
export OMP_NUM_THREADS=2
ml list 2>&1   # log the loaded modules

if [ "$SLURM_NTASKS_PER_NODE" -ne "$SLURM_GPUS_PER_NODE" ]; then
    echo "Error: Rank-to-GPU mismatch. Tasks: $SLURM_NTASKS_PER_NODE, GPUs: $SLURM_GPUS_PER_NODE"
    echo "--ntasks-per-node must be == to --gpus-per-node"   
    exit 1 
fi

if [ "$OMP_NUM_THREADS" -gt "$SLURM_CPUS_PER_TASK" ]; then
    echo "Error: OMP_NUM_THREADS ($OMP_NUM_THREADS) exceeds CPUs per task ($SLURM_CPUS_PER_TASK)."
    echo "#SBATCH -c must be >= OMP_NUM_THREADS"
    exit 1
fi

if [ "$SLURM_NNODES" -lt 2 ]; then
    BIND_SETTING="cores" 
    echo "Small case detected. Using automated core binding."
else
    BIND_SETTING="mask_cpu:7e000000000000,7e00000000000000,7e0000,7e000000,7e,7e00,7e00000000,7e0000000000"
    echo "Large case detected. Applying optimized hex masks."
fi

# Set up GPU run
cat << EOF > ./select_gpu
#!/bin/bash

export ROCR_VISIBLE_DEVICES=\$SLURM_LOCALID
exec \$*
EOF
chmod +x ./select_gpu

# Update the case file (run script is the master)
sed -i "s|\"output_directory\":.*|\"output_directory\": \"$OUTPUT_DIR\",|g" "$CASE_FILE"
sed -i "s|\"mesh_file\":.*|\"mesh_file\": \"$MESH_FILE\",|g" "$CASE_FILE"
sed -i "s|\"job_timelimit\":.*|\"job_timelimit\": \"$SBATCH_TIME\",|g" "$CASE_FILE"
cp "$CASE_FILE" "${OUTPUT_DIR}"          # keep the case next to its output (nekabl looks for it there)

# Check in the background that the log keeps being written (warns in the job output)
if [ -x "$WATCH_SCRIPT" ]; then
    "$WATCH_SCRIPT" --watch "$LOG_FILE" &
    WATCH_PID=$!
fi

# Run and log the case
srun -u --cpu-bind=${BIND_SETTING},verbose ./select_gpu ./${NEKO_EXEC} ${CASE_FILE} > "${LOG_FILE}" 2>&1

# Clean after the run
[ -n "$WATCH_PID" ] && kill "$WATCH_PID" 2>/dev/null
rm -f ./select_gpu
mv *0.* "${OUTPUT_DIR}"
if [ -n "$CLEAN_SCRIPT" ] && [ -x "$CLEAN_SCRIPT" ]; then
    "$CLEAN_SCRIPT" "${OUTPUT_DIR}"
fi

# Run postprocessing script, if nekabl is installed
if command -v nekabl-summary > /dev/null; then
    nekabl-summary "${OUTPUT_DIR}" --log "${LOG_FILE}"   # text summary of the PP (case, log, files, u*, L, zi ...)
    nekabl-explore "${OUTPUT_DIR}"                       # ~30 figures + summary.txt in ./nekabl_figures
fi
