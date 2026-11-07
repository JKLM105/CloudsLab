# Note to the Instructor regarding Phase 2

Dear Professor,

While working on the Colab notebook, I encountered a persistent authentication error during Task 5 (`auth.authenticate_user()`): 
`MessageError: Error: credential propagation was unsuccessful`.

Because this blocked the final Colab cells from running, I used a workaround to complete the phase:
1. I trained the model on the T4 GPU, then manually downloaded `model.safetensors` from the Colab environment.
2. I uploaded it to Google Cloud Shell and used `gcloud storage` to create the bucket and make the model public.
3. I manually created `phase2_report.json` using the exact metrics outputted by my Colab cells.

The model was fully trained as requested, and all deliverables are present.
