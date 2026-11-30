# Demo 1: storage, architecture

Private bucket, IAM scoped to the bucket, and signed URLs for people without access. Rendered with the ELK layout (`layout: elk`) so connections do not overlap.

```mermaid
---
config:
  layout: elk
  elk:
    mergeEdges: false
    nodePlacementStrategy: NETWORK_SIMPLEX
  flowchart:
    curve: linear
---
flowchart LR
  tf["Terraform<br/>sample-files/*"]

  subgraph people["People"]
    signer["Signer<br/>(signer_member)"]
    viewer["Viewer<br/>(viewer_member)"]
    anyone["Anyone with the link<br/>(no Google account)"]
  end

  subgraph gcp["GCP project"]
    sa["Service account<br/>demo1-app"]
    subgraph bucket["Bucket demo1-files-&lt;suffix&gt; · private"]
      pdf["sample-500kb.pdf<br/>NEARLINE"]
      png["zdjecie-produktu.png<br/>STANDARD"]
      protect["Protection<br/>uniform access · public access prevention<br/>versioning · soft delete 7 d<br/>retention 300 s (unlocked)"]
      life["Lifecycle<br/>STANDARD → 30 d → NEARLINE<br/>NEARLINE → 365 d → ARCHIVE<br/>old versions deleted after 30 d"]
    end
  end

  url["Signed URL<br/>valid 1 h"]

  tf -->|uploads| pdf
  tf -->|uploads| png
  sa -->|objectCreator + objectViewer| bucket
  viewer -->|objectViewer| bucket
  signer -->|"TokenCreator (signs as)"| sa
  signer -->|gcloud storage sign-url| url
  anyone -->|opens| url
  url -->|"reads as demo1-app"| pdf
```
