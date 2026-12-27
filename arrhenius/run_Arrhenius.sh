#!/usr/bin/env bash
#SBATCH --job-name=test_00
#SBATCH --account=naiss2026-3-667-gpu    # or naiss2026-1-3-gpu (Bolin)    
#SBATCH --time=00:45:00                  # or naiss2025-3-39-gpu (KTH)

#SBATCH --partition=gpu                  # select partition
##SBATCH --exclusive                     # avoid sharing GPU node with other users (more memory)
#SBATCH --nodes=2                        # n. of nodes = ntasks/4. Modify only this for bigger runs
#SBATCH --ntasks-per-node=4              # don't change this, it must be == --gpus-per-node
#SBATCH --gpus-per-node=4                # don't change this, it must be == --ntasks-per-node
#SBATCH --cpus-per-task=8                # 72 is max for GH200, must be >= OMP_NUM_THREADS. More is not always better.
#SBATCH --mem=0                          # avoid memory allocation on per-core basis so MPI can use all the node memory

#SBATCH -o %x_%j.o
#SBATCH -e %x_%j.e

casename="vreman"
mesh="n_16"                             
CASE_DIR="/nobackup/proj/disk/abl-simulations/personal/ldl/SIM_DIR"
CASE_FILE="${casename}.case"
NEKO_EXEC="neko_${casename}"             # user executable built with makeneko, in the submit directory

MESH_FILE="/nobackup/proj/disk/abl-simulations/personal/ldl/meshes/${mesh}.nmsh"
OUTPUT_DIR="${CASE_DIR}/output/${mesh}/${casename}/"
LOG_DIR="${CASE_DIR}/output/${mesh}/logfiles/"
LOG_FILE="${LOG_DIR}/log.run_${casename}"
CLEAN_SCRIPT="/home/ldl/scripts/clean_csv.sh"                         
WATCH_SCRIPT="/home/ldl/scripts/check_hang.sh"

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
source ~/gpu_env.sh
export OMP_NUM_THREADS=$SLURM_CPUS_PER_TASK   
ml list 2>&1   # log the loaded modules

if [ "$SLURM_NTASKS_PER_NODE" -ne "$SLURM_GPUS_PER_NODE" ]; then
    echo "Error: Rank-to-GPU mismatch. Tasks: $SLURM_NTASKS_PER_NODE, GPUs: $SLURM_GPUS_PER_NODE"
    echo "--ntasks-per-node must be == to --gpus-per-node"
    exit 1
fi

if [ "$OMP_NUM_THREADS" -gt "$SLURM_CPUS_PER_TASK" ]; then
    echo "Error: OMP_NUM_THREADS ($OMP_NUM_THREADS) exceeds CPUs per task ($SLURM_CPUS_PER_TASK)."
    exit 1
fi

# Set up GPU run
cat << EOF > ./select_gpu
#!/bin/bash
export CUDA_VISIBLE_DEVICES=\$SLURM_LOCALID
exec \$*
EOF
chmod +x ./select_gpu

# Update the case file (run script is the master)
sed -i "s|\"output_directory\":.*|\"output_directory\": \"$OUTPUT_DIR\",|g" "$CASE_FILE"
sed -i "s|\"mesh_file\":.*|\"mesh_file\": \"$MESH_FILE\",|g" "$CASE_FILE"
sed -i "s|\"job_timelimit\":.*|\"job_timelimit\": \"$SBATCH_TIME\",|g" "$CASE_FILE"

# Check in the background that the log keeps being written (warns in the job output)
if [ -x "$WATCH_SCRIPT" ]; then
    "$WATCH_SCRIPT" --watch "$LOG_FILE" &
    WATCH_PID=$!
fi

# Run and log the case
srun --unbuffered ./select_gpu ./${NEKO_EXEC} ${CASE_FILE} > "${LOG_FILE}" 2>&1

# Clean after the run
[ -n "$WATCH_PID" ] && kill "$WATCH_PID" 2>/dev/null
rm -f ./select_gpu
mv *0.* "${OUTPUT_DIR}"
if [ -n "$CLEAN_SCRIPT" ] && [ -x "$CLEAN_SCRIPT" ]; then
    "$CLEAN_SCRIPT" "${OUTPUT_DIR}"
fi

# Run postprocessing script
nekabl-summary  ${CASE_DIR}     # text summary of the PP (case, log, files, u*, L, zi ...)
nekabl-explore  ${CASE_DIR}     # ~30 figures + summary.txt in ./nekabl_figures
