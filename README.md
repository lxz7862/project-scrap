# PROJECT SCRAP

폐허가 된 제련소에서 적 메카를 파괴하고 무장 설계도를 회수하는 2D 메카 액션 RPG 프로토타입입니다. 격납고에서 무장을 고르고 출격한 뒤, 다섯 구역을 지나 워든을 격파하고 동쪽 철수구로 돌아오세요.

## 실행

| 플랫폼 | 실행 파일 |
| --- | --- |
| macOS | `build/field-refit/macos/PROJECT-SCRAP.app` |
| Windows x64 | `build/field-refit/windows/PROJECT-SCRAP.exe` |
| Linux x86-64 / Steam Deck | `build/field-refit/linux/PROJECT-SCRAP.x86_64` |

소스에서 실행하려면 Godot 4.7.2에서 `project.godot`을 열고 **F5**를 누릅니다. 처음 실행할 때 이미지와 오디오를 가져옵니다. 커맨드라인에서는 아래 명령으로 프로젝트를 가져온 후 실행할 수 있습니다.

```sh
godot --headless --path . --editor --import
godot --path .
```

메카 체형과 필드를 개선한 0.2.0 빌드의 [전후 비교 화면](build/field-refit/PROJECT-SCRAP-0.2.0-comparison.png)을 볼 수 있습니다.

이 작업 폴더의 Mac에서는 `godot` 자리에 `.local/Godot.app/Contents/MacOS/Godot`을 사용해도 됩니다. 독립 실행 빌드에는 엔진이 포함됩니다.

## SECTOR 02 붕괴 고가도로

**격납고 → 작전 출격 → SEC-02 붕괴 고가도로 → 출격 개시**에서 부스터로 고가도로를 건넙니다. 상층 사격 진지나 하층 엄폐·블레이드 회수로를 지나 차단기를 파괴하고 발키리를 요격합니다. 고전 설계도 모드는 격납고 아래의 **VIA-02**로 시작하며, 고전 맵에서 기계룡을 선택하려면 [테스트 씬](tests/scenes/sector_02_test.tscn)을 열고 **F6**을 누릅니다. [경로와 실행 검증](docs/sector-02/PLAYTEST.md)

## 조작

| 동작 | 키보드 | 패드 |
| --- | --- | --- |
| 이동 | A/D 또는 ←/→ | 좌스틱 또는 방향키 ←/→ |
| 점프 | Space 또는 K | A |
| 공격 | J 또는 Z | X / RT |
| 부스터 대시 | Shift 또는 C | RB 또는 B |
| 방어 | L 또는 X | LB / LT |
| 현장 장착 | E | Y |
| 설계도 회수 | Q | 방향키 ↑ |
| 수리·철수 | F | 방향키 ↓ |
| 일시정지 | Esc 또는 P | Start |

지상에서 에너지가 빠르게 회복되고, 공중에서 대시를 한 번 사용할 수 있습니다. 공격을 받기 직전에 적을 향해 방어하면 장갑 피해를 막습니다. 펄스 라이플은 연사, 에너지 블레이드는 3연격과 낙하 제어, 중량형 캐논은 범위 피해와 반동을 제공합니다.

드롭당 한 가지를 선택합니다. **현장 장착**은 이번 출격에 즉시 적용됩니다. **설계도 회수**는 적재 후 성공적으로 철수했을 때 격납고에서 영구 장착할 수 있게 합니다. 공장 내부 경비대와 워든을 격파하면 격벽이 열립니다. 외곽·고가도로·붕괴 구역은 적을 우회할 수 있습니다. 각 구역을 지나면 수리대를 한 번 사용할 수 있습니다.

설정에서 한국어와 영어, 배경음과 효과음, 화면 흔들림을 조정합니다. 저장은 Godot 사용자 데이터 디렉터리의 `user://pilot.cfg`에 기록합니다.

[개발 문서](docs/DEVELOPMENT.md) · [프로토타입 구현 계획](docs/superpowers/plans/prototype.md)

[도트 리소스 제작 절차 및 기계룡 테스트](docs/SPRITE_WORKFLOW.md)

공개 체크아웃에는 실행용 리소스와 제작 스크립트가 포함됩니다. 로컬 도구 설치물, 빌드, 인증·서명 파일, 작업 로그, 사용자 제공 참조 원본은 `.gitignore`로 관리합니다.
