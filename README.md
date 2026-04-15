# PhysicsBodyComponent と CollisionComponent(mode: .trigger) の競合

Apple のドキュメントには「PhysicsBodyComponent が存在する場合、RealityKit はエンティティの CollisionComponent の mode を無視する。エンティティは rigid body か trigger のどちらかにしかなれない」という注意書きがあります。
つまり sensor に .trigger モードと PhysicsBodyComponent を同時に設定しているのが問題です。
実際に同じ問題を経験した開発者が「PhysicsBodyComponent を取り除くことでコリジョンが検出できるようになった」と報告しています。

# 原因：AnchorEntity 配下のエンティティはコリジョン検出に参加できない

「2つのエンティティを直接 RealityView に追加した場合はコリジョンイベントを正しく受け取れるが、一方のエンティティを AnchorEntity に追加した場合はコリジョンの購読ができなくなる。HasAnchor プロトコルに準拠したエンティティは通常のコリジョン検出に参加できない」という報告があります。
