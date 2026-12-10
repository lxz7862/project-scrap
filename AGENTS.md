# PROJECT SCRAP 작업 지침

Godot 4 프로젝트의 기존 동작과 저장 형식을 보존한다. 라이브러리, 엔진, SDK, API, CLI의 사용법은 Context7에서 확인한다. Context7에 공식 업스트림이 색인되어 있지 않으면 공식 저장소나 문서를 확인한다.

## 도트 리소스 요청

사용자가 무장·파츠 외형을 만들거나 적용해 달라고 하면 [도트 제작 절차](docs/SPRITE_WORKFLOW.md)를 실행한다. 대상 ID와 규격은 `art_work/targets.json`에서 확인한다.

1. 대상의 실제 Godot 리소스와 리그의 부착점을 읽는다. 승인된 참조를 사용해 내장 ImageGen을 호출하고 원본과 프롬프트를 작업 폴더에 저장한다.
2. `tools/sprite_assets/job.py prepare`로 공식 Sprite Fusion Pixel Snapper CLI의 결과와 최종 배치본을 생성한다. PNG의 방향, 부착점, 투명 패딩과 실게임 크기 실루엣을 확인한다.
3. 같은 도구의 `apply`로 버전 경로에 적용하고 Godot 테스트를 실행한다. 전신을 조립하는 작업은 `idle_compare`를 설정해 정규화 전신과 실제 대기 리그를 640×360, 월드 픽셀 1배율, 같은 발바닥 기준선에서 나란히 캡처한다. 자동 복구 기록과 캡처를 작업 폴더에 보관한다.

전신 PNG 한 장에서 여러 파츠를 만드는 작업은 `tools/sprite_assets/assembly.py`의 `init` → `build` → `capture` 흐름을 사용한다. `art_work/dragon/v001/assembly.json`을 예제로 삼고 새 기체의 경계와 관절을 작업 폴더의 `assembly.json`에 보관한다.

테스트용으로 지정된 외형은 상속 테스트 씬에 연결한다. 제작 도구와 작업 원본은 개발 환경에 둔다.

## 이펙트(VFX) 제작 원칙 — PixelFx 전면 사용

모든 전투·무장·보스 패턴·물리 지형 기믹·환경 해저드·상호작용 이펙트(VFX)는 임시 도형 드로잉 대신 **PixelFx**(`.local/pixelfx/src/fx/` 프리셋 및 `node tools/asset_generators/bake_pixelfx.mjs`)를 사용해 제작한다.

1. 신규 기능·무장·기믹·바이옴 해저드를 기획하거나 구현할 때 기존 시트(`assets/effects/pixelfx/sheets.json`, `scripts/combat/pixelfx_clips.gd`)만으로 전용 연출이 부족하면 반드시 `.local/pixelfx` 프리셋(`scifi/*`, `ice/*`, `lightning/*`, `fire/*`, `impacts/*`, `projectiles/*` 등)으로 **새 PixelFx 스프라이트 시트를 추가로 구워 적용**한다.
2. 새 시트를 추가할 때는 기존 9종 코어 시트(`pulse_flash`, `cannon_flash`, `slash`, `enemy_slash`, `impact`, `blast`, `wreck`, `guard`, `collect`)를 훼손하지 않고 확장하며, `tests/check_art.py`가 기존 9종 포함 여부와 모든 신규 PixelFx 시트의 PNG 아틀라스 규격·피벗을 함께 검증하도록 유지한다.
