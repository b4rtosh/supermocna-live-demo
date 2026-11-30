# Demo 2: website, architecture

Rendered with the ELK layout (`layout: elk`) so connections do not overlap.

## Runtime: what happens when a participant opens the page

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
  phone["Participants' phones<br/>(browser)"]

  subgraph gcp["GCP project"]
    subgraph web["Bucket demo2-website-&lt;suffix&gt; · public read (allUsers)"]
      static["index.html · app.js · css<br/>(web/)"]
      cfg["config.json<br/>apiUrl · title · socials · congrats"]
    end
    subgraph run["Cloud Run function website-api (gen2) · public invoker"]
      fn["main.py<br/>POST /visit · GET /stats<br/>max 3 instances · 3 s stats cache"]
    end
    rt["Service account fn-website<br/>datastore.user"]
    db[("Firestore supermocna-&lt;suffix&gt;<br/>participants/{uuid}<br/>stats/page")]
    logs["Cloud Logging"]
  end

  phone -->|"1. load page"| static
  phone -->|"2. config.json every 10 s"| cfg
  phone -->|"3. nickname + stats every 5 s"| fn
  fn -->|runs as| rt
  rt -->|read / write| db
  fn -->|errors| logs
```

## Deployment: what `terraform apply` creates and in which order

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
  tf["terraform apply"]

  subgraph gcp["GCP project"]
    apis["APIs<br/>run · cloudfunctions · cloudbuild<br/>artifactregistry · firestore · storage · ..."]
    src["Bucket demo2-source-&lt;suffix&gt; · private<br/>function-&lt;md5&gt;.zip"]
    build["Cloud Build<br/>runs as fn-build"]
    ar["Artifact Registry<br/>gcf-artifacts"]
    fn["Cloud Run function<br/>website-api"]
    db[("Firestore<br/>supermocna-&lt;suffix&gt;")]
    web["Bucket demo2-website-&lt;suffix&gt;<br/>web/* + config.json"]
    sleep["time_sleep 60 s<br/>(IAM propagation)"]
  end

  tf -->|enables| apis
  tf -->|"zips function/"| src
  tf -->|creates| db
  tf -->|"IAM grants"| sleep
  src -->|source| build
  build -->|image| ar
  ar -->|deploys| fn
  sleep -->|then build| build
  db -->|"FIRESTORE_DATABASE env"| fn
  fn -->|"apiUrl"| web
  tf -->|"uploads web/"| web
```
