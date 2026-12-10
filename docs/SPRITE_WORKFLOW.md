# 도트 리소스 제작 절차

## 대상 지정과 생성

`art_work/targets.json`의 키로 요청을 찾는다. 예를 들어 `weapon.pulse`는 기본 펄스 라이플의 `sprite`, `rook.head`는 기본 ROOK 헤드의 `texture`를 가리킨다. `dragon.*`의 원본 작업 규격은 v001 최초 생성 기록과 함께 보관한다. 현재 기계룡 테스트 리그를 고칠 때는 `dragon_pilot.tscn`에 연결된 `resources/equipment/variants/dragon/refit/`와 `assets/variants/dragon/v001/refit/layout.json`에서 실제 대상 리소스와 앵커를 확인한다. 대상마다 참조 이미지, 기본 방향, 투명 캔버스, 목표 실루엣 크기, 앵커, 연결할 Godot 필드를 기록한다.

Codex가 참조를 확인해 ImageGen을 직접 호출한다. 새 작업은 `art_work/<family>/<version>/`에 둔다. 해당 폴더에 승인된 참조, 원본 PNG, 사용한 프롬프트와 `job.json`을 보관한다. 작업 설정의 `assets`에서 각 결과의 대상 ID와 원본을 지정한다. 단일 PNG, 절대 픽셀 `crop` 또는 분리된 동일 칸 `grid`를 지원한다. `content`는 정규화 전 실루엣을 맞추는 기준 크기이고, `canvas`는 실제 게임 PNG 크기다. 공통 `palette`와 `pixel_size`는 작업 단위로 고정한다. `offset`으로 정규화된 이미지를 정수 픽셀 위치에 옮길 수 있다.

## 로컬 실행

이 작업의 공식 CLI는 Sprite Fusion Pixel Snapper 1.0.0, 업스트림 커밋 `02f9315d73d3219274d17767b36d9a231a6b1f4b`를 사용했다. 작업 폴더에 이미 빌드되어 있다. 다른 환경에서 필요할 때만 아래 명령으로 공식 소스를 빌드한다. Cargo가 설치되어 있어야 한다. [공식 업스트림](https://github.com/Hugo-Dz/spritefusion-pixel-snapper)

```sh
git clone https://github.com/Hugo-Dz/spritefusion-pixel-snapper.git .local/spritefusion/upstream
git -C .local/spritefusion/upstream checkout --detach 02f9315d73d3219274d17767b36d9a231a6b1f4b
cargo build --locked --release --manifest-path .local/spritefusion/upstream/Cargo.toml
```

Python과 Pillow는 기존 아트 생성 환경을 사용한다. Godot 경로가 기본과 다르면 `GODOT_BIN`으로 지정한다. 동일한 공식 CLI를 별도 경로에 설치한 경우 `prepare --snapper /path/to/spritefusion-pixel-snapper`로 지정할 수 있다. 외부 실행 파일의 경로를 받는 경우 도구가 표시한 버전과 파일 해시를 기록한다.

```sh
.local/art/bin/python tools/sprite_assets/job.py prepare art_work/<family>/<version>/job.json
.local/art/bin/python tools/sprite_assets/job.py apply art_work/<family>/<version>/job.json
.local/art/bin/python tools/sprite_assets/job.py rollback art_work/<family>/<version>/job.json
```

`prepare`는 원본에서 개별 파츠를 읽고, 공통 작업 스케일로 준비한 PNG를 `inputs/`에 저장한다. 공식 CLI에 `--pixel-size`와 `--palette`를 전달하고, 출력 바이트를 `official/`에 보관한다. 그 후 알파 경계를 정리하고 정수 픽셀 캔버스에 배치한 `ready/`를 만든다. 출력이 지정 크기에 들어오지 않으면 준비 크기를 조정한 후 공식 CLI를 다시 실행한다. `previews/normalization.png`에서 CLI 입력, 공식 출력, 최종 배치를 바로 비교한다. 프로그램은 크기, 투명 여백, 팔레트, 앵커 접촉과 포구 방향을 검사한다. Codex는 실제 프레임에서 실루엣, 파츠 방향과 겹침을 확인한다.

`apply`는 준비된 결과를 `assets/variants/<family>/<version>/`에 보관하고 이전 Godot 참조를 `backups/`에 저장한다. 색상과 앵커 규격, 입력과 출력 해시 및 이전 참조를 다시 검사한다. 적용 직후 Godot을 가져오기 모드로 실행하고 작업의 테스트를 실행한다. 오류나 완료 표식 누락이 발생하면 이전 Resource를 복구한다. 세션이 중단된 경우에도 `rollback`으로 남은 작업 기록을 복구할 수 있다. 이전 버전의 PNG는 보관하며, 이후 다른 변경을 발견하면 덮어쓰지 않는다. 결과는 `prepared.json`, `applied.json`, `logs/`에 기록한다. 공개 체크아웃에서 작업을 이어갈 때는 승인된 참조 이미지를 로컬에 둔 뒤 `prepare`를 다시 실행한다.

## 전신 PNG를 모듈 파츠로 분리

정규화 전신 한 장에서 파츠를 자를 때는 같은 작업 폴더의 `assembly.json`을 사용한다. `init`은 `ready/assembly.png`의 픽셀 좌표표와 몸통 하나로 시작하는 설정을 만든다. 발바닥 기준선은 가장 아래 불투명 행의 바로 밑이다. 좌표표를 보고 파츠 경계와 관절을 설정한 뒤 `build`를 실행한다.

```sh
# 새 기체의 작업 폴더 예시
.local/art/bin/python tools/sprite_assets/assembly.py init art_work/<family>/<version>/ready/assembly.png art_work/<family>/<version>/assembly.json
.local/art/bin/python tools/sprite_assets/assembly.py build art_work/<family>/<version>/assembly.json
```

| 설정 | 기록할 값 |
| --- | --- |
| `reference` | `assembly.json` 기준으로 정규화 전신 PNG의 경로 |
| `frame_origin` | 전신 PNG에서 플레이어 원점의 `[x, y]` |
| `joints` | 목, 어깨, 무릎, 발목 등 이름별 전신 픽셀 좌표 |
| `layers` | 뒤에서 앞으로 그리는 파츠 이름 순서 |
| `parts` | 각 파츠의 `pivot`과 `polygon`. `pivot`에는 관절 이름이나 픽셀 좌표를 쓴다. 폴리곤이 겹치면 `parts`에서 먼저 선언한 항목이 공유 픽셀을 가져간다. `polygon`을 비운 파츠 하나에 나머지 픽셀을 배정할 수 있다. |
| `underlay` | 파츠의 선택 항목. `[관절 이름 또는 좌표, 반지름]`을 넣으면 위쪽 파츠에 가려지는 부분에 관절 연결용 픽셀을 넣는다. |

`build`는 `parts/`에 투명 PNG와 `layout.json`을 만들고 `previews/assembly-joints.png`에 관절 위치를 표시한다. `layout.json`에는 크롭 영역, 크롭 후 피벗, 전신 좌표와 레이어가 들어 있다. 잘린 PNG를 이 값으로 재조립해 원본과 1배율에서 비교하며, 비어 있는 파츠나 배정되지 않은 픽셀은 오류로 표시한다. 기본 출력은 작업 폴더 안에 생성된다. `--output`으로 버전별 에셋 폴더를 선택할 수 있다.

기계룡 v001은 [실제 설정 예제](../art_work/dragon/v001/assembly.json)와 [프로젝트 연결 스크립트](../tools/sprite_assets/refit_dragon.py)를 사용한다. 다른 기체는 새 작업 폴더에서 시작해 그 기체의 관절에 맞춰 설정한다. 기존 슬롯의 무기·머리처럼 독립 PNG 한 장을 바꾸는 요청은 `job.py prepare`와 `apply`를 사용한다.

## 전신 조립 비교

전신 기준이 있는 작업의 `job.json`에 `idle_compare`를 추가한다. `reference`와 선택 항목 `baseline`은 작업 폴더 기준 경로다. `scene`은 프로젝트 기준 경로이며 `battle.player`에 `ScrapPilot`이 있는 테스트 씬을 지정한다. `anchor_x`는 전신 PNG에서 플레이어의 월드 원점에 대응하는 x다. 기준 이미지의 가장 아래 불투명 행 바로 밑을 발바닥 기준선으로 쓴다.

```json
{
  "idle_compare": {
    "reference": "ready/assembly.png",
    "scene": "tests/scenes/dragon_test.tscn",
    "anchor_x": 45,
    "exact": false
  }
}
```

`apply`가 렌더러를 켜고 대기 자세, 진행 방향, 프레임 위상을 고정한다. 640×360 프레임 안에 기준 전신과 실제 테스트 씬의 리그를 월드 픽셀 1배율과 같은 발바닥 기준선으로 놓는다. `baseline`을 지정하면 이 도구로 이전에 저장한 640×360 캡처의 가운데 조립본과 새 조립본을 함께 기록한다. `previews/idle-assembly.png`와 실행 로그를 확인하고, 가려진 파츠나 관절 오차는 같은 크기의 영역을 Nearest 2배율 또는 4배율로 확인한다. 기준을 픽셀 단위로 재조립해야 하는 작업은 `exact`를 켜면 불일치 시 적용을 복구한다. 이 옵션을 쓰는 환경에는 창을 띄울 수 있는 Godot 렌더러가 필요하다.

테스트 씬에 연결을 마친 조립본은 `assembly.py capture`로 바로 비교할 수 있다. `assembly.json`의 `idle_compare.scene`에 테스트 씬 경로를 기록하거나 `--scene tests/scenes/<preview>.tscn`을 붙인다. `idle_compare.exact`를 `true`로 두면 1배율 픽셀 불일치가 오류가 된다. 기계룡 v001은 해당 설정을 포함한다.

```sh
.local/art/bin/python tools/sprite_assets/assembly.py capture art_work/dragon/v001/assembly.json
```

**요청 예시** “이 전신을 새 버전으로 도트화하고 기계룡과 같은 방식으로 파츠를 조립해서 실제 Godot 크기로 확인해줘.”

## 실증 씬

Godot에서 `tests/scenes/dragon_test.tscn`을 열고 **F6**으로 실행한다. 로컬 엔진으로 바로 실행하는 명령도 있다.

```sh
.local/Godot.app/Contents/MacOS/Godot --path . tests/scenes/dragon_test.tscn
```

**A/D** 이동, **Shift** 부스터, **J** 발사, **E** 현장 장착, **F2** 실증 씬 종료. 시작 위치 오른쪽에 블레이드와 펄스 드롭이 있다. 블레이드를 장착한 뒤 오른쪽 펄스 드롭에서 E를 누르면 기계룡의 펄스 외형을 다시 확인할 수 있다. 기본 게임의 데이터 처리와 충돌을 공유하고 테스트용 프로필 경로를 사용한다.

전신 기준 좌표에서 손목은 `(57,48)`, 펄스 그립은 `(61,49)`, 총구는 `(83,42)`에 있다. 각 텍스처에는 크롭 원점을 뺀 피벗을 쓴다. 손과 총구 마커는 같은 관절 변환과 방향 반전을 쓴다. 등부포는 독립 장착 슬롯이며, 기계룡 전용 어깨와 앞뒤 다리는 각각의 파츠를 사용한다. 사격의 충돌 경로와 수치는 원래 플레이어를 사용한다. [조립 오차 진단 및 실행 결과](../art_work/dragon/v001/previews/assembly-audit/RESULT.md)

**요청 예시** “기존 펄스 라이플을 참조해 주황 장갑과 청록 총구의 새 외형을 만들고 `weapon.pulse`에 적용한 다음 Godot에서 양방향 발사를 확인해줘.”
